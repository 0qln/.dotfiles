{
  config,
  flake,
  lib,
  ...
}: let
  gui = config.settings.uiEnv == "gui";
in {
  imports = [
    flake.homeModules.hyprland
    flake.homeModules.hyprlock
    flake.homeModules.waybar
    flake.homeModules.hyprshot
    flake.homeModules.hyprpicker
    flake.homeModules.dunst
    flake.homeModules.linux-wallpaperengine
  ];

  # The desktop this host runs; the theme styles it.
  modules.hyprland.enable = gui;
  modules.hyprlock.enable = gui;
  modules.waybar.enable = gui;
  modules.hyprshot.enable = gui;
  modules.hyprpicker.enable = gui;
  modules.dunst.enable = gui;
  modules.rofi.enable = gui;
  modules.wallpaperengine.enable = gui;

  vars = {
    # Standalone home-manager has no NixOS user to take the uid from.
    user.uid = 1000;

    monitors = rec {
      devices = {
        center = {
          name = "HDMI-A-1";
          hz = 144;
          dim.s = 1.0;
          workspaces = [1 2 3 4 5];
        };

        left = {
          name = "DP-3";
          workspaces = [6 7];
        };

        right = {
          name = "DP-2";
          workspaces = [8 9];
        };
      };

      arrangement = {
        byPictogram = "|-|";
        byName = {
          ${devices.center.name} = {
            y = 550;
          };
        };
      };
    };
  };
}
