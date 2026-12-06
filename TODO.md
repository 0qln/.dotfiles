# TODO

## Git over SSH: give gitea its own public SSH port

SSH to lifbrasir is VPN-only (`interfaces.wg_lifbrasir.allowedTCPPorts = [22]`
in `hosts/lifbrasir/configuration.nix`, plus a LAN fallback). Gitea has no SSH
server of its own and rides on the system sshd, so git over SSH is VPN-only too.
That adds nothing: the same repositories are public over HTTPS anyway, and it
makes fetching the `private` flake input depend on the tunnel.

### Fix

Gitea's built-in SSH server on its own public port, leaving the system sshd
(port 22) behind the VPN.

Done: `modules.gitea.sshPort = 2222` on lifbrasir (built-in server, clone
URLs, firewall).

Left, in this order (the URL change makes every eval fetch over 2222, so the
port has to answer first):

- Fritzbox: forward TCP 2222 to lifbrasir (192.168.178.50).
- `flake.nix` — `private` input becomes
  `git+ssh://gitea@git.07112025.xyz:2222/0qln/.private.git`.
- `home/modules/ssh/default.nix` — drop the `Host git.07112025.xyz` block that
  sends git SSH to the VPN name.

## VPN-only name (done, needs the Fritzbox exception)

`vars.hosts.lifbrasir.vpnFqdn` = `vpn.07112025.xyz`, a public A record pointing
at the tunnel address `10.100.0.1`. Anyone can resolve it, only the tunnel routes
to it. This replaced the planned split DNS (a resolver on lifbrasir plus
conditional per-client forwarding while the tunnel is up), which would have
needed reworking DNS on every client, Windows included.

Used by the `dots-lifbrasir` deploy target (`$lifbrasir`), `nix.push.cacheHost`
and the SSH config.

The record itself is kept in place by lifbrasir
(`modules.dynIp-updater.cloudflare.staticRecords`, service
`dynIp-updater.cloudflare-static`). Until it has run once the
`*.07112025.xyz` wildcard answers with the public IP, where port 22 is closed.

Needs, outside this repo:

- Fritzbox: `vpn.07112025.xyz` as a DNS rebind protection exception, otherwise
  clients resolving through it get no answer.
