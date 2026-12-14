{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.hyprshot-opts = {...}: {
    options.modules.hyprshot = {
      enable = mkEnableOption "hyprshot";
    };
  };
}
