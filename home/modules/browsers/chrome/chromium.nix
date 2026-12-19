{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.browser.chrome.chromium;
in
  with lib; {
    options.modules.browser.chrome.chromium = {
      enable = mkEnableOption "chromium";
      enableWorkSimple = mkEnableOption "work simple stuff";
    };
    # Linux only. chromium doesn't build on darwin, and on idunn writing
    # Chrome's data dir (~/Library/Application Support/Google/Chrome, where
    # Home Manager puts the extensions) is blocked, presumably by the company's
    # security software: Chrome and its extensions come from IT there.
    config = mkIf (cfg.enable && pkgs.stdenv.hostPlatform.isLinux) {
      programs.chromium = {
        enable = true;
        extensions = mkMerge [
          [(import ./extensions/bitwarden.nix)]

          (mkIf cfg.enableWorkSimple [
            (import ./extensions/passbolt.nix)
          ])
        ];
      };
    };
  }
