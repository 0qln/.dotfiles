{
  pkgs,
  config,
  lib,
  ...
}:
with lib; let
  cfg = config.modules.tools;
in {
  options.modules.tools = {
    enable = mkEnableOption "tools";
    qimgv = {
      setDefault = mkOption {
        type = types.listOf types.str;
        default = [];
        description = "Set as default app for these";
      };
    };
    worksimple.enable = mkEnableOption "worksimple stuff";
  };

  config = mkIf cfg.enable {
    home.packages = mkMerge [
      (with pkgs; [
        # files
        fzf
        fd
        tree
        unzip
        ripgrep
        srm

        # images/videos
        ffmpeg
        mpv
        imagemagick

        # networking
        iperf3

        # super important
        fastfetch

        # gsettings
        glib
      ])
      (mkIf pkgs.stdenv.hostPlatform.isLinux (with pkgs; [
        qimgv
        vlc
        nethogs
      ]))
      (mkIf cfg.worksimple.enable [
        # remote desktop client
        pkgs.remmina
      ])
    ];

    xdg.mimeApps.defaultApplications = builtins.listToAttrs (
      map (type: {
        name = type;
        value = "qimgv.desktop";
      })
      cfg.qimgv.setDefault
    );
  };
}
