{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.nixosModules.ghostfolio = {config, ...}: let
    cfg = config.modules.ghostfolio;
    secret = "ghostfolio/secrets.env";
    lib = inputs.nixpkgs.lib;
    vpnOnly = import ../../modules/wireguard-service/vpn-only.nix {inherit lib config;};
  in {
    options.modules.ghostfolio = {
      enable = mkEnableOption "Ghostfolio";

      port = mkOption {
        type = types.port;
        default = 3333;
        description = "Port Ghostfolio listens on, on localhost.";
      };

      secretsFile = mkOption {
        type = types.path;
        description = ''
          SOPS dotenv file with ACCESS_TOKEN_SALT and JWT_SECRET_KEY.
        '';
      };

      fqdn =
        import ../../modules/acme/fqdn.nix {inherit lib config;}
        // {vpnOnly = vpnOnly.option;};
    };

    config = mkIf cfg.enable (mkMerge [
      (mkIf cfg.fqdn.vpnOnly (vpnOnly.config cfg.fqdn.dn))
      {
        modules.acme.certs.${cfg.fqdn.acmeHost}.aliases = [cfg.fqdn.dn];

        # The service runs as a DynamicUser, so there is no user to own this;
        # systemd reads EnvironmentFile as root.
        sops.secrets.${secret} = {
          sopsFile = cfg.secretsFile;
          mode = "0400";
          format = "dotenv";
        };

        services = {
          ghostfolio = {
            enable = true;
            settings = {
              HOST = "127.0.0.1";
              PORT = cfg.port;
              ROOT_URL = "https://${cfg.fqdn.dn}";
            };
            environmentFiles = [config.sops.secrets.${secret}.path];
            database.createLocally = true;
            redis.createLocally = true;
          };

          nginx.virtualHosts.${cfg.fqdn.dn} = {
            forceSSL = true;
            useACMEHost = cfg.fqdn.acmeHost;
            locations."/" = {
              proxyPass = "http://127.0.0.1:${toString cfg.port}";
              extraConfig = vpnOnly.nginx cfg.fqdn.vpnOnly;
            };
          };
        };
      }
    ]);
  };
}
