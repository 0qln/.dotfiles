{...}: {
  modules.networking = {
    enable = true;
    localDNS.enable = true;
    # Only the router's own name. lifbrasir's public names resolve publicly and
    # go through the Fritzbox like on every other host, since the Fritzbox maps
    # ports (public 22 -> gitea's SSH server) and a shortcut to 127.0.0.1 would
    # skip that. Measured cost: ~5 ms per connection, which only HaRP and the
    # cache builder's git fetch pay.
    localDNS.redirects = ["/fritz.box/192.168.178.1"];
  };

  # Wired only (eno1). With WiFi up as well, replies to connections the
  # Fritzbox forwards to one interface leave through the other and get
  # dropped, which takes down the VPN and everything public.
  networking.networkmanager.unmanaged = ["wlo1"];
}
