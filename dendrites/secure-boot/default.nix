{inputs, ...}:
with inputs.nixpkgs.lib; {
  # Secure Boot via lanzaboote: systemd-boot and the kernels, signed with our
  # own keys (`sudo sbctl create-keys`, kept in /var/lib/sbctl). Enrolling the
  # keys in the firmware is a manual step, see `sbctl enroll-keys --microsoft`.
  flake.nixosModules.secure-boot = {
    config,
    pkgs,
    ...
  }: let
    cfg = config.modules.secure-boot;
  in {
    imports = [
      inputs.lanzaboote.nixosModules.lanzaboote
    ];

    options.modules.secure-boot = {
      enable = mkEnableOption "Secure Boot with lanzaboote";
    };

    config = mkIf cfg.enable {
      # lanzaboote replaces systemd-boot and installs its own
      boot.loader.systemd-boot.enable = mkForce false;
      boot.loader.grub.enable = mkForce false;

      boot.lanzaboote = {
        enable = true;
        pkiBundle = "/var/lib/sbctl";
      };

      environment.systemPackages = [pkgs.sbctl];
    };
  };
}
