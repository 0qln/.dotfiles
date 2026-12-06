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

    system = mkOption {
      type = types.str;
      description = "the system that is assumed in this flake";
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

    home = mkOption {
      type = types.submodule {
        options = {
          config = mkOption {
            type = types.submodule {
              options = {
                backup = mkOption {
                  type = types.submodule {
                    options = {
                      extension = mkOption {
                        type = types.str;
                        description = "Backup file extension";
                      };
                      command = mkOption {
                        type = types.str;
                        description = "Backup file command";
                      };
                    };
                  };
                  default = {};
                  description = "Backup configuration";
                };
              };
            };
            default = {};
            description = "General configuration";
          };
        };
      };
      default = {};
      description = "Home directory configuration";
    };
  };
}
