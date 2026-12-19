{
  pkgs,
  config,
  lib,
  ...
}:
with lib; let
  cfg = config.modules.proton.vpn;
in {
  options.modules.proton.vpn = {
    enable = mkEnableOption "proton.vpn";
  };

  config = mkIf cfg.enable {
    home.packages = mkIf pkgs.stdenv.hostPlatform.isLinux [pkgs.proton-vpn];
    # nixpkgs' proton-vpn is the linux app (NetworkManager); on macOS it's
    # Proton's own
    modules.homebrew.casks = mkIf pkgs.stdenv.hostPlatform.isDarwin ["protonvpn"];
  };
}
