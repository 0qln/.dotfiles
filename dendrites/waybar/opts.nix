{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.waybar-opts = {...}: {
    options.modules.waybar = {
      enable = mkEnableOption "waybar";
      # The host declares which widgets exist; the theme decides where they go.
      widgets = mkOption {
        type = types.listOf types.str;
        default = [
          "custom/notification"
          "clock"
          "custom/nixpkgs"
          "tray"
          "hyprland/workspaces"
          "group/expand"
          "pulseaudio"
          "bluetooth"
          "network"
          "battery"
        ];
        description = "The waybar widgets available on this host. Themes place only these.";
      };
    };
  };
}
