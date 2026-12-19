# idunn's macOS system (nix-darwin): `dots switch idunn`. Its home is the same
# as the standalone output oq-idunn-gui-foggy-forest-1.
{
  flake,
  inputs,
  ...
}: let
  user = "oq";
  theme = "foggy-forest-1";
in {
  imports = [
    inputs.nix-homebrew.darwinModules.nix-homebrew
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";

  system.primaryUser = user;
  users.users.${user}.home = "/Users/${user}";

  # todo(idunn): assumes upstream Nix from the official installer, which
  # nix-darwin then manages. With the Determinate installer: nix.enable = false.
  nix.settings = {
    experimental-features = ["nix-command" "flakes" "pipe-operators"];
    trusted-users = ["@admin"];
  };

  # Homebrew itself, installed and pinned by nix-homebrew. What it installs is
  # homebrew.casks below.
  nix-homebrew = {
    enable = true;
    inherit user;
    # take over a Homebrew that is already there
    autoMigrate = true;
  };

  # Mac apps nixpkgs can't provide.
  homebrew = {
    enable = true;
    # todo(idunn): zap uninstalls every cask not listed here. Before the first
    # switch, check `brew list --cask` for apps IT installed through Homebrew
    # and list them here too (or drop zap).
    onActivation.cleanup = "zap";
    casks = [
      "gimp" # nixpkgs builds gimp for linux only
      "nextcloud" # nextcloud-client: linux only
      "protonvpn" # nixpkgs' proton-vpn is the linux app (NetworkManager)
      # VS Code outside the nix store, so extensions may patch it (the reason
      # it runs in a container on NixOS)
      "visual-studio-code"
    ];
  };

  home-manager.users.${user} = {
    imports = [
      ../../home/users/${user}/home.nix
      ./home-vars.nix
      flake.homeModules."themes/${theme}"
    ];
    settings = {
      enable = true;
      uiEnv = "gui";
    };
    themes.${theme}.enable = true;
  };

  system.stateVersion = 6;
}
