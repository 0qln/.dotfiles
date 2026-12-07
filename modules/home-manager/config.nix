{
  inputs,
  nur,
  pkgs-hot,
  config,
  utilz,
  flake,
  ...
}: let
  inherit (config.vars.home.config) backup;
in {
  extraSpecialArgs = {
    inherit inputs;
    inherit nur;
    inherit pkgs-hot;
    inherit utilz;
    inherit flake;
  };

  # Shared by the NixOS module and standalone homeManagerConfiguration.
  sharedModules = [
    {
      home.backupFileExtension = backup.extension;
      home.backupCommand = backup.command;
    }
  ];
}
