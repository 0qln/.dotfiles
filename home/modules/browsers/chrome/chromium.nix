{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.browser.chrome.chromium;

  # chromium doesn't build on darwin, chrome does
  browser = {
    enable = true;
    extensions = lib.mkMerge [
      [(import ./extensions/bitwarden.nix)]

      (lib.mkIf cfg.enableWorkSimple [
        (import ./extensions/passbolt.nix)
      ])
    ];
  };
in
  with lib; {
    options.modules.browser.chrome.chromium = {
      enable = mkEnableOption "chromium";
      enableWorkSimple = mkEnableOption "work simple stuff";
    };
    config = mkIf cfg.enable {
      programs.chromium = mkIf pkgs.stdenv.hostPlatform.isLinux browser;
      programs.google-chrome = mkIf pkgs.stdenv.hostPlatform.isDarwin browser;
    };
  }
