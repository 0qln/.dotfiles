# devbox on macOS: a Lima VM running NixOS, where the projects the Mac chose
# run like they do on Linux. The flake generates the VM's NixOS configuration,
# nixosConfigurations."<mac>-devbox", from the Mac's (darwinModules.devbox).
# VS Code connects to it over Remote-SSH (host `devbox`); the VM starts on the
# first connection.
#
#   devbox up        start it (creating it the first time)
#   devbox rebuild   switch it to <mac>-devbox from the shared checkout
#   devbox ssh       a shell in it
#   devbox stop      stop it
{
  inputs,
  self,
  ...
}:
with inputs.nixpkgs.lib; let
  # Shared by both sides.
  instance = "devbox";
  # where the Mac's checkout and decrypted secrets show up in the VM
  flakeMount = "/mnt/dotfiles";
  secretsMount = "/mnt/mac-secrets";
  # the guest user's uid: NixOS won't make a normal user below 1000, so not
  # the Mac's; Lima gets the same, so its boot-time useradd finds the user
  uid = 1000;
in {
  # The Mac side, in the home of modules.devbox.user.
  flake.homeModules."devbox/lima" = {
    config,
    pkgs,
    ...
  }: let
    cfg = config.modules.devbox.lima;
    sshPort = 60022;

    # Lima copies this into ~/.lima/devbox/lima.yaml when creating the VM;
    # `devbox up` refreshes that copy whenever it starts a stopped VM.
    limaConfig = (pkgs.formats.yaml {}).generate "devbox-lima.yaml" {
      # todo(devbox): nixos-lima's own template uses QEMU (9p mounts); check
      # its image boots under vz with virtiofs, else fall back to qemu/9p.
      vmType = "vz";
      mountType = "virtiofs";

      # nixos-lima's base image; `devbox rebuild` turns it into the guest.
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

      user = {
        name = config.home.username;
        inherit uid;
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
      runtimeInputs = [pkgs.lima pkgs.coreutils pkgs.openssh];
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
          # builds as the user, fetching the git+ssh inputs through the Mac's
          # ssh agent (forwarded), so first make sure it holds our key;
          # activates with sudo
          rebuild)
            ssh-add -l >/dev/null 2>&1 || ssh-add
            up
            exec limactl shell "$instance" -- nixos-rebuild switch --sudo --flake "${flakeMount}#${cfg.guest}"
            ;;
          stop) exec limactl stop "$instance" ;;
          *) echo "usage: devbox up|ssh|rebuild|stop" >&2; exit 1 ;;
        esac
      '';
    };
  in {
    options.modules.devbox.lima = {
      enable = mkEnableOption "the devbox Lima VM (set by darwinModules.devbox)";
      guest = mkOption {
        type = types.str;
        example = "idunn-devbox";
        description = "The VM's nixosConfiguration.";
      };
    };

    config = mkIf cfg.enable {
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
        ProxyCommand = "sh -c '${getExe devbox} up && exec ${pkgs.netcat}/bin/nc %h %p'";
      };
    };
  };

  # The VM: NixOS from nixos-lima's image, running the Mac's projects. The
  # flake builds it with hosts/_common, like any NixOS machine, plus this and
  # modules.devbox.lima.host = the Mac's darwin configuration.
  flake.nixosModules."devbox/lima-guest" = {
    config,
    lib,
    ...
  }: let
    mac = config.modules.devbox.lima.host;
    inherit (mac.config.modules.devbox) user projects;
    macHome = mac.config.home-manager.users.${user};
  in {
    imports = [
      # the image's own config: Lima guest support, disk, boot, ssh
      "${inputs.nixos-lima}/lima.nix"
      self.nixosModules.sops
      self.nixosModules.devbox
    ];

    options.modules.devbox.lima.host = mkOption {
      type = types.raw;
      description = "The Mac's darwin configuration, whose projects the VM runs.";
    };

    config = {
      # the Mac's choice
      modules.devbox = {inherit user projects;};

      # Apple Silicon Macs run aarch64 guests
      nixpkgs.hostPlatform = replaceStrings ["darwin"] ["linux"] mac.config.nixpkgs.hostPlatform.system;

      # The VM has no key to decrypt system secrets with (the YubiKey stays on
      # the Mac), so it has none. That rules out users.<user>, whose password
      # is one: the user logs in with Lima's ssh key instead, and lima.nix lets
      # wheel sudo without a password. Home secrets are the Mac's.
      users.users.${user} = {
        isNormalUser = true;
        inherit uid;
        extraGroups = ["wheel"];
        # /run/user/<uid> must exist when home-manager activates at boot, for
        # the forwarded secrets' links.
        linger = true;
      };
      # Signing pushes to the cache needs a secret, and the cache is VPN-only.
      modules.nix.push.enable = lib.mkForce false;
      # The private cache's credentials are a secret too, so it can't
      # substitute from there and builds that itself.
      # todo(devbox): forward nix/netrc from the Mac if the builds get slow.
      modules.nix.netrcFile = lib.mkForce null;

      modules.home-manager.enable = true;

      # Rebuilt from inside the VM, from the Mac's checkout that Lima shares in
      # (`devbox rebuild`).
      # The private and ws-skills inputs come over ssh, through the Mac's ssh
      # agent, which `devbox rebuild` loads and Lima forwards.
      # todo(devbox): check the forwarded agent reaches nix's git fetches in
      # `limactl shell`.
      #
      # The shared checkout belongs to the Mac's uid, and git refuses repos
      # owned by someone else.
      # todo(devbox): check nix's flake fetcher (libgit2) accepts it too; it
      # may not read /etc/gitconfig.
      programs.git = {
        enable = true;
        config.safe.directory = flakeMount;
      };
      # where the rebuild fetches the private and ws-skills inputs from; an
      # unknown host would stop the fetch. gitea's key is the one freyja trusts,
      # GitHub's matches its published fingerprint.
      programs.ssh.knownHosts = {
        "git.07112025.xyz".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICJnMQphWrAEv2Au7W/RxTs3jUfPzi9DxwPl1rnT7ftu";
        "github.com".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
      };

      # lima-init mounts the Mac's shares at boot; home-manager links the
      # forwarded secrets into them and copies them on into the containers.
      systemd.services."home-manager-${user}" = {
        after = ["lima-init.service"];
        wants = ["lima-init.service"];
      };

      # VS Code's remote server ships a dynamically linked node.
      programs.nix-ld.enable = true;

      home-manager.users.${user} = {
        imports = [
          "${self}/home/users/${user}/home.nix"
        ];

        vars.user = {inherit uid;};

        settings = {
          enable = true;
          uiEnv = "tui";
          # the Mac's, so the forwarded secrets are the ones declared here
          inherit (macHome.settings) enableWorkSimple;
        };
        private.secrets = macHome.private.secrets;

        modules.sops.forwardFrom = secretsMount;
      };
    };
  };
}
