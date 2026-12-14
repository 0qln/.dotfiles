{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.linux-wallpaperengine-opts = {...}: {
    options.modules.wallpaperengine = {
      enable = mkEnableOption "wallpaperengine";
    };

    options.services.linux-wallpaperengine.wallpapers = mkOption {
      type = types.listOf (types.submodule {
        options.screenSpan = mkOption {
          type = types.listOf types.str;
          default = [];
          description = "List of monitors to stretch the wallpaper across (--screen-span).";
        };
        options.fullscreen.pause = mkOption {
          type = types.bool;
          default = true;
          description = "Whether to pause the wallpaper when a fullscreen application is active.";
        };

        config.monitor = mkDefault "";
      });
    };
  };
}
