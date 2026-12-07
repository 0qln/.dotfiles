# Glorious Model O Wireless (258a:2022 dongle, 258a:2011 cable), configured
# with the `mxw` CLI. libratbag/piper and gloriousctl only support the wired
# Model O and speak the wrong protocol for this mouse.
{
  pkgs,
  inputs,
  ...
}: {
  environment.systemPackages = [
    inputs.mxw.defaultPackage.${pkgs.stdenv.hostPlatform.system}
  ];

  # Let the logged-in user talk to the mouse over hidraw without sudo.
  # Not services.udev.extraRules: that lands in 99-local.rules, after
  # 73-seat-late.rules has already applied uaccess, so the tag would be ignored.
  services.udev.packages = [
    (pkgs.writeTextDir "lib/udev/rules.d/70-glorious-mxw.rules" ''
      KERNEL=="hidraw*", ATTRS{idVendor}=="258a", ATTRS{idProduct}=="2022", TAG+="uaccess"
      KERNEL=="hidraw*", ATTRS{idVendor}=="258a", ATTRS{idProduct}=="2011", TAG+="uaccess"
    '')
  ];
}
