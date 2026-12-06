# The 0qln VPN tunnel for this machine runs in WireGuard for Windows, not in
# this distro.
#
# Kernel WireGuard inside WSL cannot receive in mirrored networking mode: its
# UDP socket is opened in-kernel, so the Windows host never learns that the port
# belongs to the VM and keeps the server's handshake responses to itself (an
# inbound Hyper-V firewall rule for 51820 does not help). A tunnel on the Windows
# side is mirrored into WSL instead, so `ssh 10.100.0.1` works from here too.
#
# Activation renders the tunnel file from the sops-managed key into the Windows
# profile, ready for "Import tunnel(s) from file" in WireGuard for Windows. The
# importer copies it into its own encrypted store, so the plaintext file can be
# deleted after importing; the next switch writes it again.
{
  config,
  host-name,
  lib,
  pkgs,
  ...
}: let
  vpnName = "0qln";
  privateKey = config.sops.secrets."wg/${host-name}/privateKey".path;
  target = "${config.modules.wsl.wslconfig.windowsProfile}/.wireguard/${vpnName}.conf";

  # Everything except the private key, which only exists after sops has run.
  # No ListenPort: the Windows client picks its own, nothing has to match it.
  tail = pkgs.writeText "wg-${vpnName}-tail.conf" ''
    Address = 10.100.0.4/32

    [Peer]
    PublicKey = ${lib.fileContents ../lifbrasir/wireguard/0qln/public.key}
    Endpoint = ${config.vars.hosts.lifbrasir.fqdns.primary.dn}:51820
    # Split tunnel: only the VPN subnet goes through it.
    AllowedIPs = 10.100.0.0/24
    PersistentKeepalive = 25
  '';
in {
  system.activationScripts."wireguard-windows-${vpnName}" = {
    deps = ["setupSecrets"];
    text = ''
      # Same reasoning as wslconfig: a file for the Windows side is not worth
      # failing an activation over.
      if [ -d "$(dirname "$(dirname "${target}")")" ] && [ -r "${privateKey}" ]; then
        tmp=$(umask 077; ${pkgs.coreutils}/bin/mktemp)
        {
          echo "[Interface]"
          echo "PrivateKey = $(${pkgs.coreutils}/bin/tr -d '\n' < "${privateKey}")"
          ${pkgs.coreutils}/bin/cat ${tail}
        } > "$tmp"
        if ! ${pkgs.diffutils}/bin/cmp -s "$tmp" "${target}"; then
          ${pkgs.coreutils}/bin/mkdir -p "$(dirname "${target}")"
          ${pkgs.coreutils}/bin/cp "$tmp" "${target}"
          echo "wireguard-windows: wrote ${target} -- import it in WireGuard for Windows"
        fi
        ${pkgs.coreutils}/bin/rm -f "$tmp"
      else
        echo "wireguard-windows: Windows profile not mounted or key missing, skipping"
      fi
    '';
  };
}
