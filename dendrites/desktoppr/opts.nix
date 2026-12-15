{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.desktoppr-opts = {...}: {
    options.modules.desktoppr = {
      enable = mkEnableOption "desktoppr, the macOS wallpaper backend";
    };
  };
}
