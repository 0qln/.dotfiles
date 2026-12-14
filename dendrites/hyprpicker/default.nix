{...}: {
  flake.homeModules.hyprpicker = {
    pkgs,
    config,
    lib,
    ...
  }: let
    cfg = config.modules.hyprpicker;
  in
    with lib; {
      config = mkIf cfg.enable {
        home.packages = with pkgs; [
          hyprpicker
        ];
      };
    };
}
