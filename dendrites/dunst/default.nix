{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.dunst = {config, ...}: let
    cfg = config.modules.dunst;
  in {
    config = mkIf cfg.enable {
      services.dunst = {
        enable = true;
        inherit (cfg) settings;
      };
    };
  };
}
