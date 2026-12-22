{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.nixosModules."actual-budget" = {config, ...}: let
    cfg = config.modules."actual-budget";
    user = "actual";
  in {
    options.modules."actual-budget" = {
      enable = mkEnableOption "Actual Budget";

      port = mkOption {
        type = types.port;
        default = 5006;
        description = "Port Actual listens on, on localhost.";
      };

      stateDir = mkOption {
        type = types.str;
        default = "/var/lib/actual";
        description = ''
          Directory for Actual's SQLite files. Actual may fail to start if
          this changes after the first start, so choose it up front.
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
          Networks (CIDR) nginx lets through to Actual; everyone else is
          denied. Empty means public.
        '';
      };
    };

    config = mkIf cfg.enable {
      modules.acme.certs.${cfg.fqdn.acmeHost}.aliases = [cfg.fqdn.dn];

      # A static user instead of the module's DynamicUser: systemd only fixes
      # ownership of a DynamicUser's data under /var/lib, and stateDir may be
      # elsewhere.
      users.users.${user} = {
        isSystemUser = true;
        group = user;
      };
      users.groups.${user} = {};

      systemd.services.actual.unitConfig.RequiresMountsFor = [cfg.stateDir];

      # The module lists all three in ReadWritePaths, and systemd refuses to
      # start the unit while one of them is missing.
      systemd.tmpfiles.rules = map (dir: "d ${dir} 0700 ${user} ${user} - -") (with config.services.actual.settings; [
        dataDir
        serverFiles
        userFiles
      ]);

      services = {
        actual = {
          enable = true;
          inherit user;
          group = user;
          settings = {
            hostname = "127.0.0.1";
            inherit (cfg) port;
            dataDir = cfg.stateDir;
          };
        };

        nginx.virtualHosts.${cfg.fqdn.dn} = {
          forceSSL = true;
          useACMEHost = cfg.fqdn.acmeHost;
          locations."/" = {
            proxyPass = "http://127.0.0.1:${toString cfg.port}";
            proxyWebsockets = true;
            extraConfig = optionalString (cfg.allowFrom != []) ''
              ${concatMapStrings (net: "allow ${net};\n") cfg.allowFrom}deny all;
            '';
          };
        };
      };
    };
  };
}
