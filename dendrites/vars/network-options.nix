# Shared by the NixOS and home-manager vars modules.
{lib, ...}:
with lib; {
  options.vars = let
    domainInfoType = types.submodule {
      options = {
        registrar = mkOption {
          type = types.str;
          description = "The registrar (e.g. cloudflare, duckdns)";
        };
        dn = mkOption {
          type = types.str;
          example = "e.g. example.com";
        };
      };
    };
  in {
    domains = mkOption {
      type = types.attrsOf domainInfoType;
      default = {};
      description = "domain infos";
    };

    hosts = let
      hostInfoType = types.submodule {
        options = {
          fqdns = mkOption {
            type = types.submodule {
              options = {
                all = mkOption {
                  type = types.listOf types.str;
                  default = [];
                  description = "The fqdns that point to this host";
                };
                primary = mkOption {
                  type = domainInfoType;
                  description = "The primary fqdn";
                };
              };
            };
          };
          vpnIp = mkOption {
            type = types.str;
            default = "";
            description = "The host's wireguard tunnel IP (for ssh over the vpn).";
          };
          vpnFqdn = mkOption {
            type = types.str;
            default = "";
            description = ''
              A name in public DNS that resolves to vpnIp, for whatever is only
              reachable over the vpn. Anyone can look it up, but only a tunnel
              routes to it.
            '';
          };
          vpnNet = mkOption {
            type = types.str;
            default = "";
            description = "The host's wireguard subnet (e.g. 10.100.0.0/24).";
          };
        };
      };
    in
      mkOption {
        type = types.attrsOf hostInfoType;
        default = {};
        description = "hosts infos";
      };
  };
}
