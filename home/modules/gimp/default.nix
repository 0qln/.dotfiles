{
  config,
  pkgs,
  lib,
  ...
}:
with lib; let
  cfg = config.modules.gimp;
in {
  options.modules.gimp = {
    enable = mkEnableOption "gimp";
  };

  config = mkIf cfg.enable {
    home.packages = mkIf pkgs.stdenv.hostPlatform.isLinux [pkgs.gimp];
    # nixpkgs builds gimp for linux only; on macOS it's GIMP's own build
    modules.homebrew.casks = mkIf pkgs.stdenv.hostPlatform.isDarwin ["gimp"];
  };
}
