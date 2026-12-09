{...}: {
  # os-prober logs its "debug:" lines to the journal, and nixos-rebuild-ng shows
  # the switch unit's journal, so they flood every switch. NixOS has no way to
  # set the installer's environment, so set it on os-prober itself.
  nixpkgs.overlays = [
    (final: prev: {
      os-prober = prev.os-prober.overrideAttrs (old: {
        nativeBuildInputs = (old.nativeBuildInputs or []) ++ [final.makeWrapper];
        postFixup =
          (old.postFixup or "")
          + ''
            wrapProgram $out/bin/os-prober --set OS_PROBER_DISABLE_DEBUG 1
          '';
      });
    })
  ];

  boot.loader = {
    efi = {
      canTouchEfiVariables = true;
    };

    grub = {
      enable = true;
      device = "nodev";
      efiSupport = true;
      useOSProber = true;
      timeoutStyle = "menu";
      extraConfig = ''
        GRUB_CMDLINE_LINUX="video=efifb fbcon=rotate:1"
      '';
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
