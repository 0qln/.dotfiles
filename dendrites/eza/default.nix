{...}: {
  flake.homeModules.eza = {
    config,
    lib,
    ...
  }:
    with lib; let
      cfg = config.modules.eza;
    in {
      options.modules.eza = {
        enable = mkEnableOption "eza, a modern replacement for ls";
      };

      config = mkIf cfg.enable {
        # integration aliases `ls`, `ll`, `la`, `lt`, `lla` to eza
        programs.eza.enable = true;
      };
    };
}
