{...}: {
  modules.networking = {
    enable = true;
    doh.enable = true;
    localDNS.enable = true;
    # Only the router's own name. lifbrasir's public names resolve publicly and
    # go through the Fritzbox like on every other host, since the Fritzbox maps
    # ports (public 22 -> gitea's SSH server) and a shortcut to its LAN address
    # would skip that. Measured cost of the detour: ~3% throughput, ~2 ms.
    localDNS.redirects = ["/fritz.box/192.168.178.1"];
  };
}
