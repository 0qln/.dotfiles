{
  config,
  lib,
  ...
}:
with lib; let
  cfg = config.modules.qt;
in {
  options.modules.qt = {
    enable = mkEnableOption "Qt theming";
  };
  config = mkIf cfg.enable {
    qt = {
      enable = true;
      style = mkIf (config.theme.mode == "dark") {
        # home-manager picks the style plugins from the name: adwaita-qt for Qt 5
        # and adwaita-qt6 for Qt 6 (e.g. pinentry-qt).
        name = "adwaita-dark";
      };
    };
  };
}
