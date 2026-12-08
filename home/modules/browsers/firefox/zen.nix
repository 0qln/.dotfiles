args @ {
  inputs,
  lib,
  config,
  pkgs,
  ...
}: let
  cfg = config.modules.browser.firefox.zen;

  profiles = import ./profiles/_import.nix (args // cfg);

  # The "Transparent Zen" mod from the Zen theme store; its settings are prefs.
  transparentZen = "642854b5-88b4-4c40-b256-e035532109df";

  # CSS rgba() of the theme's terminal background at the theme's window opacity,
  # e.g. "#2d353b" and 0.7 -> "rgba(45,53,59,0.7)".
  background = let
    hex = lib.removePrefix "#" config.theme.term.background;
    channel = i: toString (lib.fromHexString (builtins.substring i 2 hex));
  in "rgba(${channel 0},${channel 2},${channel 4},${builtins.toJSON config.theme.win.opacity.background})";
in
  with lib; {
    imports = with inputs; [
      zen-browser.homeModules.twilight
    ];

    options.modules.browser.firefox.zen = {
      enable = mkEnableOption "zen";
      setDefault = mkEnableOption "set default browser";
      profiles = mkOption {
        type = types.listOf types.str;
        default = [];
        description = "a list of strings of profiles that are defined in ./profiles";
      };
    };

    config = mkIf cfg.enable {
      modules.browser._xdgDefault = mkIf cfg.setDefault (mkDefault "zen-twilight.desktop");

      programs.zen-browser = {
        enable = true;

        # any other options under `programs.firefox` are also supported here.

        profiles = mkMerge [
          profiles
          (mapAttrs (_: _: {
              mods = [transparentZen];
              settings = {
                # "TURN OFF BEFORE UNINSTALL" says the mod: drop these together with it.
                "browser.tabs.allow_transparent_browser" = true;
                "zen.widget.linux.transparency" = true;
                "mod.sameerasw.zen_bg_color_enabled" = true;
                "mod.sameerasw.zen_transparency_color" = background;
              };
            })
            profiles)
        ];
      };
    };
  }
