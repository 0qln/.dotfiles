# TODO

## `dots-lifbrasir` deploy: SSH key not selected (IP vs FQDN)

Root SSH to lifbrasir fails with `Permission denied (publickey)` — not because
the key was removed, and not because of the passphrase. The key
(`~/.ssh/server/id_ed25519`, `user@Linus-PC`) is still in `ssh-service.keys`.

Real cause: `dots-lifbrasir` connects to the VPN **IP** `10.100.0.1` (the
devshell sets `lifbrasir = (vars pkgs).hosts.lifbrasir.vpnIp`), but the SSH
config's `Host 07112025.xyz` block — which selects
`identityFile ~/.ssh/server/id_ed25519` + `addKeysToAgent yes` + `user root` —
only matches the **FQDN**. So for `root@10.100.0.1`, ssh falls back to the
default `~/.ssh/id_ed25519` (the key gitea calls `oq@freyja`), which isn't in
root's `authorized_keys` → `Permission denied (publickey)`.

The passphrase is a non-issue: `nix-copy-closure`/`ssh` run from an interactive
terminal inherit it and can prompt; `addKeysToAgent yes` then caches the key.

### Fix (minimal, no split DNS needed)

1. Add `hostname = "10.100.0.1"` to the existing `Host 07112025.xyz` block in
   `home/modules/ssh/default.nix` (same trick already used for `git.07112025.xyz`).
2. Repoint the deploy at the FQDN — `flake.nix` devshell:
   `lifbrasir = (vars pkgs).hosts.lifbrasir.fqdns.primary.dn` (was `.vpnIp`).

Then `dots-lifbrasir` → `root@07112025.xyz` → Host block matches → right key →
interactive passphrase prompt → cached in the agent.

### Or let split DNS solve it

Split DNS (below) makes `07112025.xyz` resolve to `10.100.0.1` on the VPN, so
step 1 (the `hostname` override) becomes unnecessary; you still need step 2
(repoint `dots-lifbrasir` at the FQDN).

## Cleanup: VPN-IP hardcodes to revert once split DNS lands

SSH-behind-VPN (`5511146`) broke every path that reached lifbrasir on port 22
via its public FQDN/IP. Each was patched to hardcode the tunnel address
`10.100.0.1`; split DNS would let all of these go back to the FQDN:

- `flake.nix` devshell — `lifbrasir = (vars …).hosts.lifbrasir.vpnIp` (the
  `dots-lifbrasir` deploy target).
- `home/modules/ssh/default.nix` — `Host git.07112025.xyz` →
  `hostname = "10.100.0.1"`.
- `hosts/_common/configuration.nix` — `nix.push.cacheHost = "root@…vpnIp"`
  (was `…fqdns.primary.dn`; the `nix-cache-push` drain timed out SSHing the
  public FQDN once port 22 went VPN-only). Same bug class as the deploy above.
- `home/modules/ssh/default.nix` — `Host 07112025.xyz` (root) still needs the
  same `hostname = "10.100.0.1"` override for `root@07112025.xyz` to reach
  the VPN — see the deploy section above.

## Split DNS: resolve `*.07112025.xyz` to VPN IPs only when the tunnel is up

Status: deferred. Current (SSH-only) workaround is a `Host` alias in
`home/modules/ssh/default.nix`.

### Problem

SSH to lifbrasir is only reachable over the WireGuard VPN. `git.07112025.xyz`
(and the root host `07112025.xyz`) resolve to lifbrasir's **public** IP
(`91.8.108.154`), where port 22 is firewalled:

- `hosts/lifbrasir/configuration.nix` → `interfaces.wg_lifbrasir.allowedTCPPorts = [22]`
  (commit `5511146 "put ssh access behind vpn"`).
- lifbrasir's VPN address is `10.100.0.1` (the `.1` of `10.100.0.0/24`; see
  `dendrites/vars/nixos-defaults.nix`).

### Goal

Make `*.07112025.xyz` resolve to internal IPs (`10.100.0.1`) **only while the
VPN is up**, so every service (not just SSH) takes the internal path, while still
resolving to the public IP when off-VPN. TLS is unaffected: certs are name-based,
so `https://git.07112025.xyz` → `10.100.0.1` over the VPN still validates.

### Why the naive approach fails

`modules/networking/default.nix` already has a client-side `localDNS` option
(dnsmasq with `address=` redirects), but it is a **static, always-on** redirect:
`git.07112025.xyz → 10.100.0.1` would apply even off-VPN, breaking the public web
UI. It does not satisfy "only when the VPN is up". That file already carries a
TODO about the unicorn wireguard VPN needing a custom DNS entry.

### What's needed

1. **DNS server on lifbrasir** (none exists today). `dnsmasq` / `unbound` /
   `coredns` listening on `10.100.0.1`, answering `*.07112025.xyz` with internal
   records. Cloudflare stays authoritative for the public records.
2. **Conditional client routing** — use `10.100.0.1` for the `07112025.xyz` domain
   only while the `wg_0qln` link is up. Idiomatic mechanism: systemd-resolved
   per-link domains (`Domains=~07112025.xyz` on the wg interface). BUT freyja
   currently **disables** systemd-resolved (`modules/networking/default.nix` forces
   `services.resolved.enable = false` when `doh.enable`/`localDNS.enable`), so the
   DoH (dnscrypt-proxy) setup needs reworking too.
   Alternative: a wg `postUp`/`postDown` (NixOS `postSetup`/`postShutdown`) hook
   that toggles a local dnsmasq/dnscrypt redirect as the tunnel comes up/down.

### Open decisions

- DNS server choice on lifbrasir (dnsmasq vs unbound vs coredns/adguardhome).
- Re-enable systemd-resolved (per-link domains) vs the postUp/postDown toggle on
  the existing local dnsmasq.
- Redirect the whole `07112025.xyz` zone vs just `git.07112025.xyz` + root host.

### Related

- `modules/wireguard/template.nix` — client tunnel (split-tunnel `10.100.0.0/24`,
  endpoint = lifbrasir public FQDN, `persistentKeepalive 25`; now has a resume hook).
- `modules/wireguard-service/default.nix` — server side (lifbrasir): peers
  lif `.2`, freyja `.3`, loki-gylfi `.4`; server IP `10.100.0.1`.
- `modules/networking/default.nix` — client DNS (DoH via dnscrypt-proxy, optional
  localDNS dnsmasq).
