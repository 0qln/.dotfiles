{...}: {
  # Secure Boot (lanzaboote: signed systemd-boot). Windows shows up in the
  # boot menu once its boot files are on this ESP (`bcdboot`).
  modules.secure-boot.enable = true;

  boot.loader = {
    efi = {
      canTouchEfiVariables = true;
    };

    # systemd-boot = {
    #   enable = true;
    #   # extraEntries = {
    #   #   "windows.conf" = ''
    #   #     title Windows Boot Manager
    #   #     efi EFI/Microsoft/Boot/bootmgfw.efi
    #   #   '';
    #   # };
    # };
  };
}
