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
      # trashy doesn't build on darwin
      command =
        if pkgs.stdenv.hostPlatform.isDarwin
        then getExe' pkgs.darwin.trash "trash"
        else getExe pkgs.trashy;
    };
  };
}
