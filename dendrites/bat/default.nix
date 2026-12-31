{...}: {
  flake.homeModules.bat = {
    config,
    lib,
    ...
  }:
    with lib; let
      cfg = config.modules.bat;
    in {
      options.modules.bat = {
        enable = mkEnableOption "bat, a modern replacement for cat";
      };

      config = mkIf cfg.enable {
        programs.bat.enable = true;
        home.shellAliases.cat = "bat";
      };
    };
}
