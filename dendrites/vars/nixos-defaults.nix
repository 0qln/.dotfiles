{
  lib,
  pkgs,
  ...
}:
with lib; {
  config.vars = {
    system = mkDefault "x86_64-linux";

    home.config.backup = {
      extension = "hm-bac";
      command = "${getExe pkgs.trashy}";
    };
  };
}
