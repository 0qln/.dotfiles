# TODO

## Git over SSH back on port 22 (in progress)

Gitea listens on 2222 and advertises 22 (`sshPublicPort`); the Fritzbox maps
public 22 onto it. lif and lifbrasir no longer override lifbrasir's names, so
every host takes the same path through the router. Left, in this order:

Done: Fritzbox maps external 22 to `192.168.178.50:2222` (checked: public 22
serves gitea's key, `vpn.07112025.xyz:22` and the LAN address serve sshd's);
`flake.nix` fetches `private` without a port again.

Left, on every machine: drop the `[git.07112025.xyz]:2222` known_hosts entry,
accept gitea's key under `git.07112025.xyz`, then switch.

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
