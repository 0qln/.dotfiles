{
  pkgs,
  config,
  lib,
  ...
}:
with lib; let
  cfg = config.modules.ytm;
in {
  options.modules.ytm = {
    enable = mkEnableOption "youtube music";
    stylesheet = mkOption {
      type = types.nullOr types.lines;
      default = null;
      description = "The css stylesheet";
    };
    stylesheetFile = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = "A path to the css stylesheet";
    };
  };

  config = mkIf cfg.enable {
    home.packages = [
      # youtube-music; patched so its transparent-player plugin works on Wayland
      (pkgs.pear-desktop.overrideAttrs (old: {
        patches = (old.patches or []) ++ [./transparency.patch];
      }))
    ];

    home.file.".config/ytm/stylesheet.css" = {
      text = mkIf (cfg.stylesheet != null) cfg.stylesheet;
      source = mkIf (cfg.stylesheetFile != null) cfg.stylesheetFile;
    };

    # The app writes its config.json itself, so merge in only the
    # transparent-player plugin, at the theme's background opacity.
    home.activation.ytmTransparentPlayer = let
      plugin = builtins.toJSON {
        enabled = true;
        opacity = config.theme.win.opacity.background;
        type = "none";
      };
      jq = getExe pkgs.jq;
    in
      hm.dag.entryAfter ["writeBoundary"] ''
        ytmConfig="${config.vars.appConfigHome}/YouTube Music/config.json"
        if [[ -v DRY_RUN ]]; then
          echo "would set transparent-player in $ytmConfig"
        else
          mkdir -p "$(dirname "$ytmConfig")"
          [ -s "$ytmConfig" ] || echo '{}' > "$ytmConfig"
          ${jq} --argjson p ${escapeShellArg plugin} '.plugins["transparent-player"] = $p' "$ytmConfig" > "$ytmConfig.tmp"
          mv "$ytmConfig.tmp" "$ytmConfig"
        fi
      '';
  };
}
