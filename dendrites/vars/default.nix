{...}: {
  flake.nixosModules.vars = {...}: {
    imports = [
      ./nixos-options.nix
      ./nixos-defaults.nix
      ./network-options.nix
      ./network-defaults.nix
    ];
  };

  flake.homeModules.vars = {...}: {
    imports = [
      ./hm-options.nix
      ./hm-defaults.nix
      ./network-options.nix
      ./network-defaults.nix
    ];
  };
}
