{
  config,
  pkgs,
  lib,
  ...
}:
with lib; let
  serviceName = "vikunja";
  cfg = config.modules.vikunja;
in {
  options.modules.vikunja = {
    enable = mkEnableOption "vikunja";

    serviceDataDir = mkOption {
      type = types.str;
      description = "The storage path for the home directory.";
    };

    fqdn = import ../acme/fqdn.nix {inherit lib config;};

    port = mkOption {
      type = types.int;
      default = 3456;
      description = "The port vikunja listens on.";
    };

    secretsFile = mkOption {
      type = types.path;
      description = "The path to the encrypted environment file containing.";
    };
  };

  config = mkIf cfg.enable {
    modules.acme.certs.${cfg.fqdn.acmeHost}.aliases = [cfg.fqdn.dn];

    sops.secrets = {
      "${serviceName}/secrets.env" = {
        sopsFile = cfg.secretsFile;
        mode = "0400";
        format = "dotenv";
      };
    };

    services = {
      nginx.virtualHosts = {
        ${cfg.fqdn.dn} = {
          useACMEHost = cfg.fqdn.acmeHost;
          forceSSL = true;
          locations."/" = {
            proxyPass = "http://localhost:${(toString cfg.port)}";
          };
        };
      };

      vikunja = {
        enable = true;
        package = pkgs.vikunja;

        database = {type = "postgres";};

        settings = {
          # https://vikunja.io/docs/config-options#1-service-enableregistration
          service.enableregistration = false;

          # https://vikunja.io/docs/config-options/#1-service-rootpath
          service.rootpath = "${cfg.serviceDataDir}/root";

          # https://vikunja.io/docs/config-options/#1-files-basepath
          files.basepath = mkForce "${cfg.serviceDataDir}/files";

          auth = {
            # https://vikunja.io/docs/openid/#step-2-configure-vikunja
            openid = {
              enabled = true;
            };

            # https://vikunja.io/docs/openid/#login-existing-local-user-with-openid
            local = {
              enabled = true;
            };
          };
        };

        environmentFiles = [
          config.sops.secrets."${serviceName}/secrets.env".path
        ];

        frontendHostname = cfg.fqdn.dn;
        frontendScheme = "https";

        inherit (cfg) port;
      };

      postgresql = {
        ensureDatabases = [config.services.vikunja.database.database];
        ensureUsers = [
          {
            name = config.services.vikunja.database.user;
            ensureDBOwnership = true;
            # note: the password has to be configured imperatively
            # could do it like this https://wiki.nixos.org/wiki/PostgreSQL but that feels weird ngl
          }
        ];
      };
    };

    # ensure files exist with respective permissions
    systemd.services.vikunja = let
      dir = cfg.serviceDataDir;
    in {
      # nixpkgs orders vikunja after postgres but doesn't require it.
      requires = ["postgresql.target"];
      unitConfig.RequiresMountsFor = [dir];
      serviceConfig = {
        ExecStartPre = [
          "+${pkgs.coreutils}/bin/mkdir -p ${dir}/root"
          "+${pkgs.coreutils}/bin/mkdir -p ${dir}/files"
          "+${pkgs.coreutils}/bin/chown -R vikunja:vikunja ${dir}"
        ];
        ReadWritePaths = mkForce dir;
        ProtectSystem = mkForce "yes";
      };
    };
  };
}
