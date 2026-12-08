args @ {
  inputs,
  lib,
  config,
  pkgs,
  ...
}: let
  cfg = config.modules.browser.firefox.zen;

  # A profile lists its mods (see ./mods) like its extensions; the flake wants
  # their ids in `mods`, and each mod's prefs go into the profile's settings
  # (the profile's own settings win).
  withMods = _: profile: let
    mods = profile.mods or [];
  in
    profile
    // {
      mods = map (m: m.id) mods;
      settings = lib.mergeAttrsList (map (m: m.settings) mods) // (profile.settings or {});
    };

  profiles = lib.mapAttrs withMods (import ./profiles/_import.nix (args // cfg));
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

        inherit profiles;
      };
    };
  }
