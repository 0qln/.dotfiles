{...}: {
  modules.networking = {
    enable = true;
    doh.enable = true;
    wifiInterface = "wlo1";
  };
}
