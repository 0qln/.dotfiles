{
  lib,
  config,
  ...
}: let
  dunstctl = lib.getExe' config.services.dunst.package "dunstctl";
in {
  "tooltip" = false;
  "format" = " ";
  # re-show the last notification (click again for older ones)
  "on-click" = "${dunstctl} history-pop";
  # do not disturb
  "on-click-right" = "${dunstctl} set-paused toggle";
  "escape" = true;
}
