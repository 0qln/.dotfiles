# TODO

## Notes

### SSH to lifbrasir

- Port 22 (system sshd) is VPN-only (`interfaces.wg_lifbrasir.allowedTCPPorts`
  in `hosts/lifbrasir/configuration.nix`, plus a LAN fallback). Reach it as
  `vpn.07112025.xyz` (`vars.hosts.lifbrasir.vpnFqdn`): a public A record
  pointing at the tunnel address `10.100.0.1`. Anyone can resolve it, only the
  tunnel routes to it. Used by `$lifbrasir` (`dots-lifbrasir`),
  `nix.push.cacheHost` and the SSH config.
- Git over SSH is public, on gitea's own SSH server
  (`modules.gitea.sshPort = 2222`, reached as public port 22 through the
  Fritzbox), so it needs neither the VPN nor any SSH config rewrite.
- No host may resolve lifbrasir's public names locally (no dnsmasq
  `localDNS.redirects` to its LAN address or 127.0.0.1): that skips the
  Fritzbox's port mapping and lands on sshd. The detour through the router was
  measured at ~3% throughput / ~2 ms from a LAN client, and ~5 ms per
  connection for lifbrasir reaching itself.

### Bootstrapping

- lifbrasir keeps the `vpn.07112025.xyz` record in place itself
  (`modules.dynIp-updater.cloudflare.staticRecords`, service
  `dynIp-updater.cloudflare-static`). Until it has run once the
  `*.07112025.xyz` wildcard answers with the public IP, where port 22 is
  closed, so a lifbrasir set up from scratch has to be deployed by address the
  first time: `lifbrasir=10.100.0.1 dots-lifbrasir switch`.
- The Fritzbox drops DNS answers with private addresses unless the name is a
  DNS rebind protection exception; `vpn.07112025.xyz` is one.

### Why not split DNS

A resolver on lifbrasir plus per-client forwarding of `07112025.xyz` while the
tunnel is up would have meant reworking DNS on every client (dnscrypt-proxy on
freyja, dnsmasq on lif, the Windows resolver under WSL), for the one benefit of
routing names that already work publicly through the tunnel.
