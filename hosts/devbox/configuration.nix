# The Linux VM on the Mac (see dendrites/devbox): what loki is under WSL, a
# NixOS that runs the distrobox projects, reached from the Mac's VS Code over
# Remote-SSH.
{
  flake,
  inputs,
  lib,
  ...
}: {
  imports = [
    ../_common
    # the image's own config: Lima guest support, disk, boot, ssh
    "${inputs.nixos-lima}/lima.nix"
    flake.nixosModules.sops
    flake.nixosModules.odoo
    flake.nixosModules.kimai
    flake.nixosModules.checkmk
  ];

  # The VM has no key to decrypt system secrets with (the YubiKey stays on the
  # Mac), so it has none. That rules out users.oq, whose password is one: oq
  # logs in with Lima's ssh key instead, and lima.nix lets wheel sudo without
  # a password. Home secrets come from the Mac (see dendrites/devbox).
  #
  # uid 1000, as NixOS won't make a normal user below that. The devbox
  # dendrite gives Lima the same, so its boot-time useradd finds oq already.
  # todo(devbox): check that lima-init then only adds Lima's ssh key to oq,
  # and that the first `nixos-rebuild` from the base image (which has no oq
  # declared yet) keeps the user it created.
  users.users.oq = {
    isNormalUser = true;
    uid = 1000;
    extraGroups = ["wheel"];
    # /run/user/1000 must exist when home-manager activates at boot, for the
    # forwarded secrets' links.
    linger = true;
  };
  # Signing pushes to the cache needs a secret, and the cache is VPN-only.
  modules.nix.push.enable = lib.mkForce false;
  # The private cache's credentials are a secret too, so it can't substitute
  # from there and builds that itself.
  # todo(devbox): forward nix/netrc from the Mac if the builds get slow.
  modules.nix.netrcFile = lib.mkForce null;

  modules = {
    odoo.enable = true;
    kimai.enable = true;
    checkmk.enable = true;
    home-manager.enable = true;
  };

  # Rebuilt from inside the VM, from the Mac's checkout that Lima shares in:
  #   devbox rebuild
  # todo(devbox): the `private` input comes from gitea over ssh; check the VM
  # gets through with the forwarded ssh agent/keys (and gitea's host key).
  #
  # The shared checkout belongs to the Mac's uid, and git refuses repos owned
  # by someone else.
  # todo(devbox): check nix's flake fetcher (libgit2) accepts it too; it may
  # not read /etc/gitconfig.
  programs.git = {
    enable = true;
    config.safe.directory = "/mnt/dotfiles";
  };

  # Apple Silicon. mkDefault, so it can be tried as x86_64 on a Linux host.
  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";

  # lima-init mounts the Mac's shares at boot; home-manager links the
  # forwarded secrets into them and copies them on into the containers.
  systemd.services.home-manager-oq = {
    after = ["lima-init.service"];
    wants = ["lima-init.service"];
  };

  # VS Code's remote server ships a dynamically linked node.
  programs.nix-ld.enable = true;

  home-manager = {
    users.oq = _: {
      imports = [
        ../../home/users/oq/home.nix
        ./home-vars.nix
        flake.homeModules.odoo
        flake.homeModules.kimai
        flake.homeModules.checkmk
      ];

      settings = {
        enable = true;
        uiEnv = "tui";
        enableWorkSimple = true;
      };

      modules = {
        odoo.enable = true;
        kimai.enable = true;
        checkmk.enable = true;
        # the Mac's decrypted secrets, which the devbox dendrite shares in
        sops.forwardFrom = "/mnt/mac-secrets";
      };

      private.secrets.ssh = {
        server = true;
        work = true;
        work-devops = true;
      };
    };
  };
}
