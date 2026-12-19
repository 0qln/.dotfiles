{
  inputs,
  self,
  ...
}:
with inputs.nixpkgs.lib; {
  flake.nixosModules.sops = {
    pkgs,
    config,
    ...
  }: let
    cfg = config.sops;
    # store the secret copies in a path managed by sops nix (/run/secrets/)
    # sops will remove the automatically after since they are not specified
    # in sops.secrets
    identitiesSecrets = "sops/all-keys.g.txt";
    identitiesFile = "/run/secrets/${identitiesSecrets}";

    identityType = types.submodule {
      options = {
        name = mkOption {
          type = types.str;
          description = "Name/identifier for this identity";
          example = "main-age-key";
        };
        file = mkOption {
          type = types.path;
          description = "Path to the age identity file";
          example = "./secrets/age-key.txt";
        };
      };
    };
  in {
    imports = [
      inputs.sops-nix.nixosModules.sops
    ];

    options.sops = {
      enable = mkEnableOption "sops";
      enableYubikeyIntegration = mkOption {
        type = types.bool;
        # default to not using the yubi dependencies when
        # we don't have any yubi keys.
        default = builtins.length cfg.yubiIdentities != 0;
        description = "Whether to enable yubi key integration.";
      };
      identities = mkOption {
        type = types.listOf identityType;
        default = [];
        description = "e.g. age key identities";
      };
      yubiIdentities = mkOption {
        type = types.listOf identityType;
        default = [];
        description = "yubi key identities";
      };
    };

    config = mkIf cfg.enable {
      sops = {
        defaultSopsFormat = "yaml";
        age.keyFile = identitiesFile;
      };

      environment.systemPackages = mkMerge [
        # smart card daemon
        (mkIf cfg.enableYubikeyIntegration [pkgs.pcsclite])
      ];

      # https://github.com/NixOS/nixpkgs/blob/0d00f23f023b7215b3f1035adb5247c8ec180dbc/nixos/modules/system/activation/activation-script.nix
      system.activationScripts = let
        # Copy the age identities to somewhere outside of the nix store, since sops
        # does not allow paths to the nix store.
        identitiesScript = {
          name = "setupIdentitiesFile";
          exec = let
            appendIdentity = i:
            #bash
            ''
              echo "# === ${i.name} ===" >> "${identitiesFile}"
              cat ${i.file} >> "${identitiesFile}"

            '';
          in
            #bash
            ''
              mkdir -p "$(dirname "${identitiesFile}")"
              echo "" > "${identitiesFile}"
              # yubiIdentities should come after the normal age identities. this way,
              # sops will try them last and the activationScript will not fail if
              # something was not yet set up correctly for the yubi keys.
              ${strings.concatStrings (
                map appendIdentity (cfg.identities ++ (optionals cfg.enableYubikeyIntegration cfg.yubiIdentities))
              )}
              chmod 400 "${identitiesFile}"
            '';
        };

        yubiScript = {
          name = "setupYubikeyForSopsNix";
          exec = with pkgs;
          #bash
            ''
              # idea: https://github.com/Mic92/sops-nix/issues/377#issuecomment-2926579189
              PATH=$PATH:${makeBinPath [age-plugin-yubikey]}
              ${runtimeShell} -c "mkdir -p /var/lib/pcsc && ln -sfn ${ccid}/pcsc/drivers /var/lib/pcsc/drivers"

              echo "pcscd: $(${toybox}/bin/pgrep pcscd)"

              if ! ${toybox}/bin/pgrep pcscd > /dev/null ; then

                # pcscd has some dependencies that sometimes aren't yet loaded when
                # we start up pcscd, so we will wait a bit ...
                # https://pcsclite.apdu.fr/

                # TODO: find a better solution, maybe just copy the fucking systemd
                # service module of nixpkgs in herer idkkkkkk

                echo "waiting for dependencies..."
                for i in {1..10}
                do
                 echo "Loop spin:" $i
                  sleep 1
                done
                echo "done waiting"

                echo starting pcscd...
                ${pcsclite}/bin/pcscd

                echo "pcscd: $(${toybox}/bin/pgrep pcscd)"
              fi
            '';
        };

        setupSecretsScript = {
          name = "setupSecrets";
          # exec is implemented by the sops-nix module.
        };
      in {
        # idk why but 'deps' does not work anymore so using
        # alphabetic ordering instead ヽ(‘ー`)ノ
        "__0_${identitiesScript.name}" = {
          text = identitiesScript.exec;
          # deps = [];
        };
        "__1_${yubiScript.name}" = mkIf cfg.enableYubikeyIntegration {
          text = yubiScript.exec;
          # deps = [identitiesScript.name];
        };
        ${setupSecretsScript.name} = {
          # deps = mkMerge [
          #   [identitiesScript.name]
          #   (mkIf cfg.enableYubikeyIntegration [yubiScript.name])
          # ];
        };
      };

      # setting this to false fixes the problem where age-plugin-yubikey does not work, due to there
      # being either 2 or no pcscd processes running. One could probably modify the systemd service
      # with some ExecPre thingy to clean up the script above but i currently could not find success
      # while trying this.
      services.pcscd = mkIf cfg.enableYubikeyIntegration {
        enable = mkForce false;
      };
    };
  };

  flake.homeModules.sops = {
    config,
    options,
    pkgs,
    lib,
    ...
  }: let
    cfg = config.modules.sops;
    inherit (config.utils) userRuntimeDir;
    inherit (pkgs.stdenv.hostPlatform) isDarwin;

    # darwin has no /run/user: scratch files go to the per-user temp dir,
    # which only exists at runtime, and the stamp and key stub to the state
    # dir.
    runtimeDir =
      if isDarwin
      then ''"$(/usr/bin/getconf DARWIN_USER_TEMP_DIR)"''
      else escapeShellArg userRuntimeDir;
    darwinStateDir = "${config.xdg.stateHome}/sops-nix";
    sopsAgent = "org.nix-community.home.sops-nix";

    # The manifest references every secret file (and, through its build-time
    # check, the wrapper) by store path: it changes exactly when they do. The
    # wrapper stamps it after a successful run; activation reads the new one
    # from the service script.
    yubikeyExecStart =
      if isDarwin
      then toString config.launchd.agents.sops-nix.config.Program
      else toString config.systemd.user.services.sops-nix.Service.ExecStart;
    yubikeyStamp =
      if isDarwin
      then "${darwinStateDir}/applied"
      else "${userRuntimeDir}/sops-nix.applied";

    # sops reads the YubiKey PIN only from /dev/tty, which a systemd service
    # lacks. So this wraps sops-install-secrets: it asks for the PIN with
    # pinentry and types it into a pty that sops runs in.
    yubikeyUnlock = pkgs.writeShellApplication {
      name = "sops-install-secrets";
      runtimeInputs = with pkgs;
        [
          coreutils
          gnugrep
        ]
        # darwin has its own `script` and notifications (osascript)
        ++ optionals (!isDarwin) [
          libnotify
          util-linux # script
        ]
        ++ [
          yubikey-manager
          config.theme.pinentry
        ];
      text = let
        real = "${options.sops.package.default}/bin/sops-install-secrets";
        pinentry =
          if isDarwin
          then "pinentry-mac"
          else "pinentry";
        notify =
          if isDarwin
          then ''notify() { [[ $1 == --* ]] && shift; /usr/bin/osascript -e 'on run argv' -e 'display notification (item 2 of argv) with title (item 1 of argv)' -e 'end run' "$1" "''${2:-}" || true; }''
          else ''notify() { notify-send --app-name=sops-nix "$@" || true; }'';
        # Runs sops-install-secrets in a pty, as sops reads the PIN only from
        # /dev/tty, typing in the PIN from stdin; its own output goes to $log.
        # macOS' script(1) and stty(1) lost the PIN on the way, so there a
        # small helper does it.
        ptyRun = pkgs.writeText "pty-run.py" ''
          import os, pty, sys, termios

          log, argv = sys.argv[1], sys.argv[2:]
          secret = sys.stdin.buffer.read()
          pid, fd = pty.fork()
          if pid == 0:
              # the pty is the child's stdin and controlling terminal
              attrs = termios.tcgetattr(0)
              attrs[3] &= ~termios.ECHO
              termios.tcsetattr(0, termios.TCSANOW, attrs)
              out = os.open(log, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
              os.dup2(out, 1)
              os.dup2(out, 2)
              os.execv(argv[0], argv)
          # waits in the pty's input queue until the plugin reads it
          os.write(fd, secret)
          # drop what the child writes to the terminal (its prompts) until it ends
          while True:
              try:
                  if not os.read(fd, 1024):
                      break
              except OSError:
                  break
          _, status = os.waitpid(pid, 0)
          sys.exit(os.waitstatus_to_exitcode(status))
        '';
        inPty =
          if isDarwin
          then ''${pkgs.python3}/bin/python3 ${ptyRun} "$log" ${real} "$@"''
          else ''script -qec "stty -echo; exec $(printf '%q ' ${real} "$@") >$(printf '%q' "$log") 2>&1" /dev/null'';
        # stubs naming a YubiKey slot, not secret. Copied one by one so the
        # wrapper doesn't depend on the whole repo source.
        stubs = map (s: builtins.path {path = s;}) (filesystem.listFilesRecursive ../../yubis);
        # Verifies the PIN read from stdin on the YubiKey with the serial
        # given. A wrong PIN exits 3 and prints the tries remaining.
        verifyPin = pkgs.writeText "verify-pin.py" ''
          import sys
          from ykman.device import list_all_devices
          from yubikit.core.smartcard import SmartCardConnection
          from yubikit.piv import InvalidPinError, PivSession

          serial = int(sys.argv[1])
          pin = sys.stdin.readline().rstrip("\n")
          for dev, info in list_all_devices():
              if info.serial == serial:
                  with dev.open_connection(SmartCardConnection) as conn:
                      try:
                          PivSession(conn).verify_pin(pin)
                      except InvalidPinError as e:
                          print(e.attempts_remaining)
                          sys.exit(3)
                  sys.exit(0)
          sys.exit(1)
        '';
      in
        # bash
        ''
          # Build-time manifest check: no YubiKey involved.
          for arg in "$@"; do
            case $arg in -check-mode=*) exec ${real} "$@" ;; esac
          done

          keyFile=${escapeShellArg config.sops.age.keyFile}
          ${optionalString isDarwin "mkdir -p ${escapeShellArg darwinStateDir}\n"}${notify}

          # One plugged-in key only: for a missing one the plugin asks on the
          # tty to insert it, and that question would swallow the PIN. One, so
          # the prompt can name the key whose PIN it wants.
          umask 077
          selectKey() {
            local serials stub s
            serial=""
            serials=$(ykman list --serials 2>/dev/null || true)
            for stub in ${escapeShellArgs (map toString stubs)}; do
              s=$(grep -oP 'Serial: \K[0-9]+' "$stub")
              if grep -qxF "$s" <<< "$serials"; then
                serial=$s
                cat "$stub" > "$keyFile"
                return 0
              fi
            done
            return 1
          }

          # sops-install-secrets doesn't pass on the plugin's "Invalid PIN"
          # error, so a wrong PIN shows as fewer tries remaining.
          pinTries() {
            ykman --device "$serial" piv info 2>/dev/null \
              | grep -oP '^PIN tries remaining:\s*\K[0-9]+' || true
          }

          # pinentry speaks Assuan; it percent-encodes only %, CR and LF.
          askpin() {
            local out line desc
            if [[ -n $serial ]]; then
              desc="Unlock your secrets with YubiKey $serial."
            else
              desc="Plug in your YubiKey and enter its PIN to unlock your secrets."
            fi
            out=$({
              printf 'SETTITLE sops-nix\nSETDESC %s\nSETPROMPT PIN:\n' "$desc"
              if [[ -n $1 ]]; then printf 'SETERROR %s\n' "$1"; fi
              printf 'GETPIN\nBYE\n'
            } | ${pinentry}) || true
            while IFS= read -r line; do
              if [[ $line == "D "* ]]; then
                line=''${line#D }
                printf '%s' "''${line//%25/%}"
                return 0
              fi
            done <<< "$out"
            return 1
          }

          log=$(mktemp -p ${runtimeDir} sops-nix.XXXXXX)
          # sops also loads $XDG_CONFIG_HOME/sops/age/keys.txt and
          # ~/.ssh/id_{ed25519,rsa}. Hide them: decryption must need the
          # YubiKey, and a passphrase prompt for an ssh key would take the PIN.
          # sops-install-secrets itself only needs $XDG_RUNTIME_DIR.
          emptyHome=$(mktemp -d -p ${runtimeDir} sops-nix-home.XXXXXX)
          trap 'rm -rf "$log" "$emptyHome"' EXIT
          error=""
          while :; do
            # Prompt right away, even without a key: the window stays until
            # answered, a notification is easily missed.
            selectKey || true
            if ! pin=$(askpin "$error"); then
              echo "PIN entry cancelled" >&2
              exit 1
            fi
            # The plugin re-asks for a PIN of the wrong length, finds no more
            # input and fails; catch it here without spending an attempt.
            if (( ''${#pin} < 6 || ''${#pin} > 8 )); then
              error="A PIN has 6 to 8 characters."
              continue
            fi
            # The key may have been plugged in or swapped while prompting.
            if ! selectKey; then
              error="No YubiKey found. Plug one in."
              continue
            fi

            # Check the PIN first: with a wrong one sops fails without a
            # touch, so only then ask for it. Other failures fall through.
            vrc=0
            left=$(printf '%s\n' "$pin" | ykman script --force ${verifyPin} "$serial" 2>/dev/null) || vrc=$?
            if (( vrc == 3 )); then
              unset pin
              if (( left == 0 )); then
                notify --urgency=critical "YubiKey $serial: PIN locked" "Unblock it with the PUK: ykman piv access unblock-pin"
                exit 1
              fi
              error="Wrong PIN, $left tries remaining."
              continue
            fi

            notify "Touch your YubiKey to unlock secrets"
            # The pty may echo the PIN before stty runs, so its output is
            # dropped; sops' own output goes to $log.
            tries=$(pinTries)
            rc=0
            printf '%s\n' "$pin" | HOME=$emptyHome XDG_CONFIG_HOME=$emptyHome SHELL=${pkgs.bash}/bin/bash timeout 120 \
              ${inPty} \
              > /dev/null || rc=$?
            unset pin
            cat "$log" >&2

            if (( rc == 0 )); then
              # the manifest is the last argument
              printf '%s\n' "''${!#}" > ${escapeShellArg yubikeyStamp}
              exit 0
            fi
            left=$(pinTries)
            # empty: key unplugged or unreadable, so unknown; just fail
            if [[ -n $tries && -n $left ]] && (( left < tries )); then
              if (( left == 0 )); then
                notify --urgency=critical "YubiKey $serial: PIN locked" "Unblock it with the PUK: ykman piv access unblock-pin"
                exit "$rc"
              fi
              error="Wrong PIN, $left tries remaining."
              continue
            fi
            exit "$rc"
          done
        '';
    };
  in {
    imports = [
      inputs.sops-nix.homeManagerModules.sops
      self.homeModules.yubi
      ./forward.nix
    ];

    options.modules.sops = {
      enable = mkEnableOption "sops";
      yubikey.enable = mkEnableOption "decrypting with a YubiKey instead of a key file";
    };

    config = mkIf cfg.enable {
      home.packages = with pkgs; [
        sops
      ];

      modules.yubi.enable = mkIf cfg.yubikey.enable true;

      sops = {
        defaultSopsFormat = "yaml";
        age.keyFile =
          if cfg.yubikey.enable
          # identities of the plugged-in YubiKeys, written when the service starts
          then
            (
              if isDarwin
              then "${darwinStateDir}/yubikey-identities.txt"
              else "${userRuntimeDir}/sops-yubikey-identities.txt"
            )
          else "${config.xdg.configHome}/sops/age/keys.txt";
        age.plugins = mkIf cfg.yubikey.enable [pkgs.age-plugin-yubikey];
        package = mkIf cfg.yubikey.enable yubikeyUnlock;
        # darwin has no /run; sops-nix's defaults work there
        defaultSymlinkPath = mkIf pkgs.stdenv.hostPlatform.isLinux "${userRuntimeDir}/secrets";
        defaultSecretsMountPoint = mkIf pkgs.stdenv.hostPlatform.isLinux "${userRuntimeDir}/secrets.d";
      };

      # pinentry needs the graphical session. sops-nix isn't wanted by its
      # target directly: sd-switch starts inactive units of active targets on
      # every switch and waits for them, i.e. for the PIN. A trigger that
      # stays active starts it at login without blocking instead.
      systemd.user.services = mkIf (cfg.yubikey.enable && !isDarwin) {
        sops-nix = {
          Unit.After = ["graphical-session.target"];
          Install.WantedBy = mkForce [];
        };
        sops-nix-login = {
          Unit = {
            Description = "Start sops-nix at login, without waiting for the YubiKey";
            After = ["graphical-session.target"];
          };
          Service = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${config.systemd.user.systemctlPath} --user start --no-block sops-nix.service";
          };
          Install.WantedBy = ["graphical-session.target"];
        };
      };

      # sops-nix restarts the service on every activation and waits for it,
      # which would ask for the PIN on every switch. Restart only when the
      # manifest changed since the last successful run, without waiting, and
      # after systemd has loaded the new unit.
      #
      # On darwin it's a launchd agent that runs at login. Home Manager
      # restarts it when its plist (and so the manifest) changed; this starts
      # it again only if the last run didn't get through, e.g. a cancelled
      # PIN prompt. kickstart without -k leaves a running agent alone.
      home.activation.sops-nix = mkIf cfg.yubikey.enable (mkForce (
        if isDarwin
        then
          lib.hm.dag.entryAfter ["setupLaunchAgents"]
          # bash
          ''
            manifest=$(${pkgs.gnugrep}/bin/grep -o '/nix/store/[^ ]*-manifest\.json' ${escapeShellArg yubikeyExecStart} || true)
            if [[ -z $manifest || "$(${pkgs.coreutils}/bin/cat ${escapeShellArg yubikeyStamp} 2>/dev/null)" != "$manifest" ]]; then
              run /bin/launchctl kickstart "gui/$(id -u)/${sopsAgent}" \
                || warnEcho "sops-nix: couldn't start ${sopsAgent}"
            else
              verboseEcho "sops-nix: secrets unchanged, not restarting"
            fi
            unset manifest
          ''
        else
          lib.hm.dag.entryAfter ["reloadSystemd"]
          # bash
          ''
            systemdStatus=$(${config.systemd.user.systemctlPath} --user is-system-running 2>&1 || true)
            if [[ $systemdStatus == running || $systemdStatus == degraded ]]; then
              manifest=$(${pkgs.gnugrep}/bin/grep -o '/nix/store/[^ ]*-manifest\.json' ${escapeShellArg yubikeyExecStart} || true)
              if [[ -z $manifest || "$(${pkgs.coreutils}/bin/cat ${escapeShellArg yubikeyStamp} 2>/dev/null)" != "$manifest" ]]; then
                run ${config.systemd.user.systemctlPath} --user restart --no-block sops-nix
              else
                verboseEcho "sops-nix: secrets unchanged, not restarting"
              fi
            fi
            unset systemdStatus manifest
          ''
      ));
    };
  };
}
