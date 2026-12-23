# `fqdn.vpnOnly` for a service behind nginx: nginx lets only VPN clients
# through, and the service's name resolves to this server's VPN address, so
# the clients' split tunnel routes it. Only services that use all three parts
# offer the option; one that ignored it would silently stay public.
#
#   let vpnOnly = import ../../modules/wireguard-service/vpn-only.nix {inherit lib config;};
#   options.modules.<service>.fqdn.vpnOnly = vpnOnly.option;
#   config = mkIf cfg.fqdn.vpnOnly (vpnOnly.config cfg.fqdn.dn);
#   locations."/".extraConfig = vpnOnly.nginx cfg.fqdn.vpnOnly;
{
  lib,
  config,
}:
with lib; let
  wg = config.modules.wireguard-service;
  dynIp = config.modules.dynIp-updater.cloudflare;
in {
  option = mkOption {
    type = types.bool;
    default = false;
    description = "Whether only clients of this host's VPN may reach the service.";
  };

  nginx = enabled:
    optionalString enabled ''
      allow ${wg.net};
      deny all;
    '';

  config = dn: {
    assertions = [
      {
        assertion = wg.enable;
        message = "${dn} is vpnOnly: enable modules.wireguard-service on this host.";
      }
      {
        assertion = dynIp.enable;
        message = "${dn} is vpnOnly: its name resolves to the VPN address through modules.dynIp-updater.cloudflare, enable it.";
      }
    ];

    # Resolvable by anyone, routed only by the tunnel. The Fritzbox drops
    # private answers unless the name is a DNS rebind protection exception.
    modules.dynIp-updater.cloudflare.staticRecords.${dn} = wg.ip;
  };
}
