{
  inputs,
  self,
  ...
}: {
  flake.homeModules.waybar = {
    pkgs,
    config,
    lib,
    ...
  }:
    with lib; let
      cfg = config.modules.waybar;
    in {
      imports = [self.homeModules.bluetooth];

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

      # docs:
      # waybar in nix:
      #   - https://mynixos.com/home-manager/option/programs.waybar.settings
      # waybar general:
      #   - https://github.com/Alexays/Waybar/wiki/Configuration
      # templating syntax:
      #   - https://docs.gtk.org/Pango/pango_markup.html#pango-markup
      # inspiration
      #   - https://github.com/Alexays/Waybar/blob/master/resources/config.jsonc
      #   - https://github.com/RoastBeefer00/nix-home/blob/main/nix_modules/waybar.nix
      #   - https://gitlab.com/Zaney/zaneyos/-/tree/main/modules/home/waybar?ref_type=heads
      config = let
        bars = let
          s = config.programs.waybar.settings;
        in
          if isList s
          then s
          else attrValues s;
        # A bar that defines the widget's config needs what the config references,
        # whether or not the bar's layout places the widget.
        definesWidget = w: any (bar: bar ? ${w}) bars;
      in
        mkIf cfg.enable (mkMerge [
          {
            programs.waybar = {
              package = inputs.waybar.packages.${pkgs.stdenv.hostPlatform.system}.waybar.overrideAttrs (oldAttrs: {
                doCheck = false;
                mesonFlags = (oldAttrs.mesonFlags or []) ++ ["-Dtests=disabled"];
              });
              enable = true;
              style = mkDefault ./waybar.css;
              systemd = {
                enable = true;
              };
            };
          }

          # The hyprland module the custom/rotate-screen widget toggles.
          (mkIf (definesWidget "custom/rotate-screen") {
            modules.hyprland.modules = {
              # todo: https://knowledgebase.frame.work/en_us/tablet-mode-and-screen-rotation-on-linux-SJkaIhBSbg
              # is this any better / even relevant?
              "rotate-screen".conf = let
                inherit (config.vars) monitors;
                inherit (config.utils.hyprLua) toLua;
                n = "center";
                v = monitors.devices.${n};
                monitor =
                  config.utils.fmtMonitor_lua
                  n
                  v
                  (monitors.arrangement.byName.${v.name} // {r = 2;});
              in
                #lua
                ''
                  hl.monitor(${toLua monitor})
                  hl.config(${toLua {
                    input = {
                      touchdevice.transform = 2;
                      tablet.transform = 2;
                      touchpad = {
                        flip_x = true;
                        flip_y = true;
                      };
                    };
                  }})
                '';
            };
          })
        ]);
    };
}
