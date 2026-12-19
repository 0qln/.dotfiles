{
  pkgs,
  config,
  lib,
  ...
}: let
  cfg = config.modules.nextcloud;
in
  with lib; {
    options.modules.nextcloud = {
      enable = mkEnableOption "nextcloud";
    };

    config = mkIf cfg.enable {
      home.packages = mkIf pkgs.stdenv.hostPlatform.isLinux [pkgs.nextcloud-client];

      services.nextcloud-client = mkIf pkgs.stdenv.hostPlatform.isLinux {
        enable = true;
        startInBackground = true;
      };

      # nextcloud-client is linux only; on macOS it's Nextcloud's own app
      modules.homebrew.casks = mkIf pkgs.stdenv.hostPlatform.isDarwin ["nextcloud"];
    };
  }
