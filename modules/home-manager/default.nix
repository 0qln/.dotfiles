{
  pkgs,
  lib,
  pkgs-hot,
  pkgs-stable,
  config,
  inputs,
  utilz,
  flake,
  ...
}:
with lib; let
  cfg = config.modules.home-manager;
in {
  options.modules.home-manager = {
    enable = mkEnableOption "home-manager";
  };

  imports = with inputs; [
    home-manager.nixosModules.home-manager
  ];

  config = mkIf cfg.enable {
    home-manager = let
      configuration = import ./config.nix {
        inherit (pkgs) nur;
        inherit pkgs;
        inherit pkgs-hot;
        inherit pkgs-stable;
        inherit inputs;
        inherit config;
        inherit utilz;
        inherit flake;
      };
    in
      configuration
      // {
        useGlobalPkgs = false;
        useUserPackages = true;
      };
  };
}
