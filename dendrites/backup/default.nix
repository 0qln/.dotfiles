# backup: restic snapshots of a host's data onto disks you plug in. Plugging a
# disk in starts the run: the services on `quiesceMounts` are stopped so their
# files (databases included) are copied at rest, restic backs up and prunes,
# everything is started again, the disk is unmounted and ntfy says it can come
# out. Failures are reported by failure-notify like any other unit.
#
# Plugging a bus-powered USB disk in can knock other bus-powered disks off the
# bus while it spins up, before this service gets to stop anything. Stop the
# quiesced mounts by hand before plugging in. Restoring: see README.md.
{
  inputs,
  self,
  ...
}:
with inputs.nixpkgs.lib; {
  flake.nixosModules.backup = {
    config,
    pkgs,
    utils,
    ...
  }: let
    cfg = config.modules.backup;
    mountUnit = path: "${utils.escapeSystemdPath path}.mount";
    deviceUnit = path: "${utils.escapeSystemdPath path}.device";
    password = "backup/password";
    runningUnits = name: "/run/backup-${name}.units";
  in {
    imports = [self.nixosModules.failure-notify];

    options.modules.backup = {
      enable = mkEnableOption "restic backups onto plugged-in disks";

      paths = mkOption {
        type = types.listOf types.str;
        default = [];
        description = "What to back up: the host adds whole drives, modules add data kept elsewhere.";
      };

      exclude = mkOption {
        type = types.listOf types.str;
        default = [];
        description = "restic exclude patterns, for what can be recreated (thumbnails, caches, images).";
      };

      quiesceMounts = mkOption {
        type = types.listOf types.str;
        default = [];
        description = ''
          Mount points whose services are stopped during the backup: stopping
          the mount stops every unit that requires it, then it is mounted
          again on its own. Never `/`.
        '';
      };

      passwordFile = mkOption {
        type = types.path;
        description = ''
          The sops encrypted restic repository password. Without it the
          backups can't be read, so it must stay decryptable without this host.
        '';
      };

      pruneOpts = mkOption {
        type = types.listOf types.str;
        default = ["--keep-last 5" "--keep-monthly 12" "--keep-yearly 10"];
        description = "Which snapshots `restic forget --prune` keeps after each run.";
      };

      disks = mkOption {
        type = types.attrsOf (types.submodule {
          options = {
            mountPoint = mkOption {
              type = types.str;
              description = "Where the disk mounts; its device comes from `fileSystems`.";
            };
            repository = mkOption {
              type = types.str;
              default = "restic";
              description = "The repository's directory on the disk.";
            };
          };
        });
        default = {};
        description = "Disks that get a backup whenever they're plugged in.";
      };
    };

    config = mkIf cfg.enable {
      assertions =
        [
          {
            assertion = !elem "/" cfg.quiesceMounts;
            message = "modules.backup.quiesceMounts can't contain `/`: stopping it stops the system.";
          }
          {
            assertion = config.modules.failure-notify.enable;
            message = "modules.backup reports through ntfy: enable modules.failure-notify.";
          }
        ]
        ++ mapAttrsToList (name: disk: {
          assertion = config.fileSystems ? ${disk.mountPoint};
          message = "modules.backup.disks.${name}: no fileSystems entry for ${disk.mountPoint}.";
        })
        cfg.disks;

      # restic stores owners as numbers. The uids NixOS hands out dynamically
      # (immich, …) are only recorded here; without it a restore onto a fresh
      # install can end up owned by the wrong users.
      modules.backup.paths = ["/var/lib/nixos"];

      sops.secrets.${password} = {
        sopsFile = cfg.passwordFile;
        format = "binary";
        mode = "0400";
      };

      services.restic.backups =
        mapAttrs (name: disk: {
          repository = "${disk.mountPoint}/${disk.repository}";
          passwordFile = config.sops.secrets.${password}.path;
          initialize = true;
          inherit (cfg) paths exclude;
          # By default restic only takes a snapshot with the exact same paths
          # as parent, and forget counts each path set separately: adding a
          # path would mean a full re-read and a group retention never
          # thins out. Each disk is its own repository with one job, so the
          # host alone identifies the series.
          extraBackupArgs = ["--group-by host"];
          pruneOpts = cfg.pruneOpts ++ ["--group-by host"];
          # started by plugging the disk in, not by a timer
          timerConfig = null;

          # Remembers what ran, so cleanup can bring back exactly that:
          # starting multi-user.target again misses units only an
          # already-active target wants (phpfpm-nextcloud via phpfpm.target).
          backupPrepareCommand = ''
            set -e
            systemctl list-units --type=service --state=active --plain --no-legend \
              | cut -d' ' -f1 > ${escapeShellArg (runningUnits name)}
            ${concatMapStrings (m: ''
                systemctl stop ${escapeShellArg (mountUnit m)}
                systemctl start ${escapeShellArg (mountUnit m)}
              '')
              cfg.quiesceMounts}
          '';

          # Runs after success and failure alike.
          backupCleanupCommand =
            # bash
            ''
              units=${escapeShellArg (runningUnits name)}
              # One at a time and read raw: names carry escapes (`\x2d`) that
              # xargs would eat, and one unit systemd rejects would fail the
              # whole batch.
              if [ -f "$units" ]; then
                while IFS= read -r unit; do
                  systemctl start --no-block -- "$unit" || echo "couldn't start $unit" >&2
                done < "$units"
                rm -f "$units"
              fi
              if umount ${escapeShellArg disk.mountPoint}; then
                msg=${escapeShellArg "${disk.mountPoint} is unmounted, the disk can be unplugged."}
              else
                msg=${escapeShellArg "Couldn't unmount ${disk.mountPoint}: unmount it before unplugging."}
              fi
              if [ "$SERVICE_RESULT" = success ]; then
                curl -fsS --retry 3 \
                  -H ${escapeShellArg "Title: ${config.networking.hostName}: backup to ${name} done"} \
                  -H "Tags: floppy_disk" \
                  -d "$msg" \
                  "$(cat ${config.sops.secrets."failure-notify/ntfyUrl".path})"
              fi
            '';
        })
        cfg.disks;

      systemd.services = mapAttrs' (name: disk: let
        device = deviceUnit config.fileSystems.${disk.mountPoint}.device;
      in
        nameValuePair "restic-backups-${name}" {
          wantedBy = [device];
          after = [device];
          path = with pkgs; [curl util-linux];
          unitConfig.RequiresMountsFor = [disk.mountPoint];
          # A private mount namespace would make cleanup's umount unmount the
          # disk only for this unit, leaving it mounted on the host.
          serviceConfig.PrivateTmp = mkForce false;
        })
      cfg.disks;
    };
  };
}
