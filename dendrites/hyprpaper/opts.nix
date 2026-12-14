{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.hyprpaper-opts = {config, ...}: let
    cfg = config.modules.hyprpaper;
  in {
    options.modules.hyprpaper = {
      enable = mkEnableOption "hyprpaper";
      autostart = config.utils.mkEnableOption "automatically execute on startup" cfg.enable;
    };
  };
}
