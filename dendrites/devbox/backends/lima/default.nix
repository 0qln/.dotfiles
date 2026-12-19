# devbox: on macOS, a Lima VM running the NixOS config hosts/devbox, which runs
# the distrobox projects (odoo, kimai, checkmk) like loki does under WSL.
# VS Code connects to it over Remote-SSH (host `devbox`); the VM starts on the
# first connection.
#
#   devbox up        start it (creating it the first time)
#   devbox rebuild   switch it to hosts/devbox from the shared checkout
#   devbox ssh       a shell in it
#   devbox stop      stop it
{...}: {
  flake.homeModules.devbox = {
    config,
    lib,
    pkgs,
    ...
  }: let
    cfg = config.modules.devbox;
    instance = "devbox";
    sshPort = 60022;

    # Where the Mac's checkout and decrypted secrets show up in the VM.
    flakeMount = "/mnt/dotfiles";
    secretsMount = "/mnt/mac-secrets"; # = modules.sops.forwardFrom there

    # Lima copies this into ~/.lima/devbox/lima.yaml when creating the VM;
    # `devbox up` refreshes that copy whenever it starts a stopped VM.
    limaConfig = (pkgs.formats.yaml {}).generate "devbox-lima.yaml" {
      # todo(devbox): nixos-lima's own template uses QEMU (9p mounts); check
      # its image boots under vz with virtiofs, else fall back to qemu/9p.
      vmType = "vz";
      mountType = "virtiofs";

      # nixos-lima's base image; `devbox rebuild` turns it into hosts/devbox.
      images = [
        {
          location = "https://github.com/nixos-lima/nixos-lima/releases/download/v0.2.2/nixos-lima-v0.2.2-aarch64.qcow2";
          arch = "aarch64";
          digest = "sha512:bfcb703cdbad28cfd27438dc009408a859f3c4f575d3598d9627ea712c66128e0fa015de2010ce42bb724abc49f45029a4fc81891fb1a04c567378a6fdf31903";
        }
        {
          location = "https://github.com/nixos-lima/nixos-lima/releases/download/v0.2.2/nixos-lima-v0.2.2-x86_64.qcow2";
          arch = "x86_64";
          digest = "sha512:cdf15475c6f799d3a355da50147fa81316e43e159b1b2e76eb21046f9fe8499770840ef876daaf85a2f5eb3a73445c4fa87d0337533fdf6f116d80c40806fbc9";
        }
      ];

      cpus = 4;
      memory = "8GiB";
      disk = "100GiB";

      # the user hosts/devbox declares, so lima-init finds it there
      user = {
        name = config.home.username;
        uid = 1000;
        home = "/home/${config.home.username}";
      };

      # Only these, not the Mac's whole home.
      # todo(devbox): the secrets dir is a symlink into sops-nix's per-boot
      # temp dir, and its target changes when the secrets do. Check Lima
      # follows it, and that the VM sees new secrets after a change (else
      # restart the VM, or share the temp dir's secrets.d instead).
      mounts = [
        {
          location = config.vars.flake.dir;
          mountPoint = flakeMount;
          writable = false;
        }
        {
          location = config.sops.defaultSymlinkPath;
          mountPoint = secretsMount;
          writable = false;
        }
      ];

      ssh = {
        localPort = sshPort;
        loadDotSSHPubKeys = false;
        forwardAgent = true;
      };

      # From nixos-lima's template: NixOS has Lima intercept the host's DHCP
      # otherwise (nixos-lima/nixos-lima#50).
      portForwards = [
        {
          proto = "udp";
          guestPort = 68;
          guestIP = "0.0.0.0";
          ignore = true;
        }
      ];

      containerd = {
        system = false;
        user = false;
      };
    };

    devbox = pkgs.writeShellApplication {
      name = "devbox";
      runtimeInputs = [pkgs.lima pkgs.coreutils];
      text = ''
        instance=${instance}
        limaDir="''${LIMA_HOME:-$HOME/.lima}/$instance"

        # all to stderr: `up` is the ssh ProxyCommand, whose stdout is the
        # connection
        up() {
          local status
          status=$(limactl list --format '{{.Status}}' "$instance" 2>/dev/null || true)
          case $status in
            Running) ;;
            "")
              limactl create --tty=false --name "$instance" ${limaConfig}
              limactl start --tty=false "$instance"
              ;;
            *)
              install -m 644 ${limaConfig} "$limaDir/lima.yaml"
              limactl start --tty=false "$instance"
              ;;
          esac
        } >&2

        case ''${1:-} in
          up) up ;;
          ssh) shift; up; exec ssh ${instance} "$@" ;;
          # builds as oq (with the forwarded ssh agent, for the private
          # input), activates with sudo
          rebuild) up; exec limactl shell "$instance" -- nixos-rebuild switch --sudo --flake "${flakeMount}#${instance}" ;;
          stop) exec limactl stop "$instance" ;;
          *) echo "usage: devbox up|ssh|rebuild|stop" >&2; exit 1 ;;
        esac
      '';
    };
  in {
    config = lib.mkIf cfg.enable {
      home.packages = [pkgs.lima devbox];

      # `ssh devbox`, and VS Code's Remote-SSH, start the VM if it's down.
      # todo(devbox): VS Code gives up after remote.SSH.connectTimeout (15s by
      # default); a cold VM may take longer, so raise it if the first
      # connection times out.
      programs.ssh.settings.${instance} = {
        HostName = "127.0.0.1";
        Port = sshPort;
        User = config.home.username;
        IdentityFile = "${config.home.homeDirectory}/.lima/_config/user";
        IdentitiesOnly = true;
        ForwardAgent = true;
        # the VM's host key changes whenever it's recreated
        StrictHostKeyChecking = false;
        UserKnownHostsFile = "/dev/null";
        LogLevel = "ERROR";
        ProxyCommand = "sh -c '${lib.getExe devbox} up && exec ${pkgs.netcat}/bin/nc %h %p'";
      };
    };
  };
}
