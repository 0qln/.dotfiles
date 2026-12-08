# https://github.com/Alexays/Waybar/wiki/Module:-Hyprland
{
  config,
  lib,
  ...
}: {
  "format" = "{icon}";
  "format-icons" = {
    "active" = "";
    "default" = "";
    "empty" = "";
  };
  # Show the workspaces of every monitor, not just this bar's (the
  # 3-monitor layout has the widget on one bar only).
  "all-outputs" = true;
  # Each monitor's workspaces stay on that monitor.
  "persistent-workspaces" =
    lib.mapAttrs' (_: device: lib.nameValuePair device.name device.workspaces)
    config.vars.monitors.devices;

  # todo:
  # - add a button where when clicked it adds a workspace
  # - when rightclicked on a workspace symbol, that workspace is closed.
}
