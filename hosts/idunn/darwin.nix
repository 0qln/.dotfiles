# idunn's macOS system (nix-darwin): `dots switch idunn`. Its home is the same
# as the standalone output oq-idunn-gui-foggy-forest-1, which doesn't build
# though: the casks its apps need come with this system.
{flake, ...}: let
  user = "oq";
  theme = "foggy-forest-1";
in {
  imports = [
    flake.darwinModules.macos
    flake.darwinModules.nix
    flake.darwinModules.homebrew
    flake.darwinModules.devbox
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";

  system.primaryUser = user;
  users.users.${user}.home = "/Users/${user}";

  # todo(idunn): assumes upstream Nix from the official installer, which
  # nix-darwin then manages. With the Determinate installer: nix.enable = false.

  # the Mac apps nixpkgs can't provide, as Homebrew casks the apps' modules
  # ask for
  modules.homebrew.enable = true;

  # in the devbox VM (idunn-devbox), reached with VS Code's Remote-SSH
  modules.devbox = {
    inherit user;
    projects = {
      odoo.enable = true;
      kimai.enable = true;
      checkmk.enable = true;
    };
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
