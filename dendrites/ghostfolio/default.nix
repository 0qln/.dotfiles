{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.nixosModules.ghostfolio = {config, ...}: let
    cfg = config.modules.ghostfolio;
    secret = "ghostfolio/secrets.env";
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

      fqdn = {
        dn = mkOption {
          type = types.str;
          description = "The primary FQDN.";
        };

        acmeHost = mkOption {
          type = types.str;
          description = "The host domain that has an SSL certificate.";
        };
      };

      allowFrom = mkOption {
        type = types.listOf types.str;
        default = [];
        example = ["10.100.0.0/24"];
        description = ''
          Networks (CIDR) nginx lets through to Ghostfolio; everyone else is
          denied. Empty means public.
        '';
      };
    };

    config = mkIf cfg.enable {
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
            extraConfig = optionalString (cfg.allowFrom != []) ''
              ${concatMapStrings (net: "allow ${net};\n") cfg.allowFrom}deny all;
            '';
          };
        };
      };
    };
  };
}
