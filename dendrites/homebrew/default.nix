# Homebrew on macOS, for the casks home modules ask for (modules.homebrew.casks
# in homebrew-opts): nix-homebrew installs and pins Homebrew itself, and
# nix-darwin's homebrew module installs the casks.
{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.darwinModules.homebrew = {config, ...}: let
    cfg = config.modules.homebrew;
    casks =
      config.home-manager.users
      |> attrValues
      |> concatMap (home: home.modules.homebrew.casks)
      |> unique;
  in {
    imports = [
      inputs.nix-homebrew.darwinModules.nix-homebrew
    ];

    options.modules.homebrew = {
      enable = mkEnableOption "Homebrew, for the casks home modules ask for";
    };

    config = mkIf cfg.enable {
      nix-homebrew = {
        enable = true;
        user = config.system.primaryUser;
        # take over a Homebrew that is already there
        autoMigrate = true;
      };

      homebrew = {
        enable = true;
        # todo(idunn): zap uninstalls every cask nothing asks for. Before the
        # first switch, check `brew list --cask` for apps IT installed through
        # Homebrew, and keep them (or drop zap).
        # TODO: onActivation.cleanup = "zap";
        inherit casks;
      };

      home-manager.sharedModules = [
        {modules.homebrew.enable = true;}
      ];
    };
  };
}
