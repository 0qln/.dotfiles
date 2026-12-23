{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.nixosModules."actual-budget" = {config, ...}: let
    cfg = config.modules."actual-budget";
    user = "actual";
    lib = inputs.nixpkgs.lib;
    vpnOnly = import ../../modules/wireguard-service/vpn-only.nix {inherit lib config;};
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

      fqdn =
        import ../../modules/acme/fqdn.nix {inherit lib config;}
        // {vpnOnly = vpnOnly.option;};
    };

    config = mkIf cfg.enable (mkMerge [
      (mkIf cfg.fqdn.vpnOnly (vpnOnly.config cfg.fqdn.dn))
      {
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
              extraConfig = vpnOnly.nginx cfg.fqdn.vpnOnly;
            };
          };
        };
      }
    ]);
  };
}
