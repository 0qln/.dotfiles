{
  lib,
  config,
  ...
}:
# A Zen mod from the theme store: https://zen-browser.app/mods
# - id: the mod's UUID in https://github.com/zen-browser/theme-store/blob/main/themes.json
# - settings: its preferences (see the mod's preferences.json), set as prefs.
let
  # CSS rgba() of the theme's terminal background at the theme's window opacity,
  # e.g. "#2d353b" and 0.7 -> "rgba(45,53,59,0.7)".
  background = let
    hex = lib.removePrefix "#" config.theme.term.background;
    channel = i: toString (lib.fromHexString (builtins.substring i 2 hex));
  in "rgba(${channel 0},${channel 2},${channel 4},${builtins.toJSON config.theme.win.opacity.background})";
in {
  id = "642854b5-88b4-4c40-b256-e035532109df";
  settings = {
    # "TURN OFF BEFORE UNINSTALL" says the mod: drop these together with it.
    "browser.tabs.allow_transparent_browser" = true;
    "zen.widget.linux.transparency" = true;
    "mod.sameerasw.zen_bg_color_enabled" = true;
    "mod.sameerasw.zen_transparency_color" = background;

    "mod.sameerasw.zen_no_shadow" = true;
    "mod.sameerasw.zen_urlbar_zoom_anim" = true;
    "mod.sameerasw.zen_trackpad_anim" = true;
  };
}
