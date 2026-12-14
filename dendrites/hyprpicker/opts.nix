{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.hyprpicker-opts = {...}: {
    options.modules.hyprpicker = {
      enable = mkEnableOption "hyprpicker";
    };
  };
}
