{...}: {
  flake.homeModules.desktoppr = {
    pkgs,
    config,
    lib,
    ...
  }: let
    cfg = config.modules.desktoppr;

    # like wallust: the center wallpaper of this host's monitor arrangement
    mons = config.vars.monitors;
    wallpaper = config.theme.wallpapers.arrangements.${mons.arrangement.byPictogram}.center;
  in
    with lib; {
      config = mkIf cfg.enable {
        # macOS keeps the picture, so setting it on activation is enough.
        # Doesn't fail the switch: an MDM profile may lock the wallpaper.
        home.activation.desktoppr = hm.dag.entryAfter ["writeBoundary"] ''
          run ${getExe pkgs.desktoppr} ${escapeShellArg wallpaper} \
            || warnEcho "desktoppr: couldn't set the wallpaper (locked by MDM?)"
        '';
      };
    };
}
