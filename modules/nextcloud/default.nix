{
  config,
  inputs,
  pkgs,
  pkgs-server,
  lib,
  ...
}:
with lib; let
  serviceName = "nextcloud";
  package = pkgs-server.nextcloud33;
  cfg = config.modules.${serviceName};
in {
  imports = [
    ./harp.nix
    inputs.self.nixosModules.backup
  ];

  options.modules.${serviceName} = {
    enable = mkEnableOption serviceName;

    storagePath = mkOption {
      type = types.str;
      description = "The storage path for the home directory.";
    };

    serviceSystemUser = mkOption {
      type = types.str;
      default = "nextcloud";
      description = "The user that this service will operate under.";
    };

    serviceSystemGroup = mkOption {
      type = types.str;
      default = "nextcloud";
      description = "The group of the serviceUser.";
    };

    dbSystemUser = mkOption {
      type = types.str;
      default = "nextcloud";
      description = "The user that this service will operate under.";
    };

    dbHost = mkOption {
      type = types.str;
      default = "localhost:3306";
      description = "The database host.";
    };

    dbUser = mkOption {
      type = types.str;
      default = "nextcloud";
      description = "The database user account for this service.";
    };

    dbName = mkOption {
      type = types.str;
      default = "nextcloud";
      description = "The name of the database";
    };

    adminpassFile = mkOption {
      type = types.path;
      description = "The path to the encrypted admin pass file.";
    };

    dbpassFile = mkOption {
      type = types.path;
      description = "The path to the encrypted db password file.";
    };

    dbpassFileHashed = mkOption {
      type = types.path;
      description = "The path to the encrypted db pass user password file.";
    };

    primaryFqdn = mkOption {
      type = types.str;
      description = "The primary fqdn.";
    };
    acmeHost = mkOption {
      type = types.str;
      description = "The host domain that has an ssl certificate.";
    };

    localFqdns = mkOption {
      type = types.listOf types.str;
      default = [];
      description = "Local fsdns.";
    };
  };

  config = mkIf cfg.enable {
    networking.firewall = {
      allowedTCPPorts = [
        443
        80
      ];
    };

    sops.secrets = {
      "${serviceName}/dbpass" = {
        sopsFile = cfg.dbpassFile;
        owner = cfg.serviceSystemUser;
        group = cfg.serviceSystemUser;
        mode = "0400";
        format = "binary";
      };

      # setting user password: https://github.com/Mic92/sops-nix?tab=readme-ov-file#setting-a-users-password
      "${serviceName}/dbpassHashed" = {
        sopsFile = cfg.dbpassFileHashed;
        format = "binary";
        neededForUsers = true;
      };

      "${serviceName}/adminpass" = {
        sopsFile = cfg.adminpassFile;
        owner = cfg.serviceSystemUser;
        group = cfg.serviceSystemUser;
        mode = "0400";
        format = "binary";
      };
    };

    modules.acme.certs.${cfg.acmeHost}.aliases = [cfg.primaryFqdn];

    services = {
      nginx.virtualHosts = {
        ${cfg.primaryFqdn} = {
          useACMEHost = cfg.acmeHost;
          forceSSL = true;
        };
      };

      nextcloud = {
        enable = true;
        inherit package;

        # PHP2Shell (CVE-2026-109618 / CVE-2026-109619) is fixed in 8.4.27;
        # `nixpkgs` still has 8.4.26. see the nixpkgs-php input in flake.nix.
        phpPackage = inputs.nixpkgs-php.legacyPackages.${pkgs.stdenv.hostPlatform.system}.php84;

        hostName = cfg.primaryFqdn;
        home = cfg.storagePath;
        database.createLocally = false;
        enableImagemagick = true;
        https = true;
        appstoreEnable = true;
        autoUpdateApps = {
          enable = true;
          startAt = "Sun 13:00:00";
        };
        config = {
          dbtype = "mysql";
          dbname = cfg.dbName;

          dbuser = cfg.dbUser;
          dbpassFile = "/run/secrets/${serviceName}/dbpass";

          dbhost = cfg.dbHost;
        };
        settings = rec {
          default_phone_region = "DE";
          trusted_domains = [cfg.primaryFqdn] ++ cfg.localFqdns;
          enable_previews = true;
          enabledPreviewProviders = [
            "OC\\Preview\\PNG"
            "OC\\Preview\\JPEG"
            "OC\\Preview\\GIF"
            "OC\\Preview\\BMP"
            "OC\\Preview\\XBitmap"
            "OC\\Preview\\MP3"
            "OC\\Preview\\TXT"
            "OC\\Preview\\MarkDown"
            "OC\\Preview\\OpenDocument"
            "OC\\Preview\\Krita"
            "OC\\Preview\\HEIC"
          ];
          maintenance_window_start = 3;
          # trusted_proxies =
          #   [
          #     "127.0.0.1"
          #     "::1"
          #   ]
          #   ++ trusted_domains;
        };
      };

      # this correctly changes the php.ini file given to the phpfpm-nextcloud service, but that
      # doesn't fix the error so idgaf
      phpfpm.phpOptions = ''
        opcache.interned_strings_buffer = 12
      '';

      mysql = {
        ensureDatabases = [cfg.dbName];
        ensureUsers = [
          {
            name = cfg.dbUser;
            ensurePermissions = {
              "${cfg.dbName}.*" = "ALL PRIVILEGES";
            };
          }
        ];
      };
    };

    # nixpkgs only orders setup after mysql with database.createLocally, which
    # is off here. Without this, a slow mysql start (crash recovery) loses the
    # race and setup fails with "No such file or directory" on the socket.
    systemd.services.nextcloud-setup = {
      after = ["mysql.service"];
      requires = ["mysql.service"];
      unitConfig.RequiresMountsFor = [cfg.storagePath];
    };
    systemd.services.nextcloud-update-db.unitConfig.RequiresMountsFor = [cfg.storagePath];
    systemd.services.nextcloud-cron.unitConfig.RequiresMountsFor = [cfg.storagePath];
    systemd.services.nextcloud-update-plugins.unitConfig.RequiresMountsFor = [cfg.storagePath];
    systemd.services.phpfpm-nextcloud.unitConfig.RequiresMountsFor = [cfg.storagePath];

    # nextcloud regenerates previews from the files
    modules.backup.exclude = ["${cfg.storagePath}/data/appdata_*/preview"];

    # Nextcloud re-persists `apps_paths` — which embeds the unstable Nix store
    # path of its webroot — into config.php whenever any config value is written.
    # After a rebuild + garbage collection that baked-in path dangles and every
    # `occ` command fails with "App directory … not found". The authoritative
    # `apps_paths` lives in override.config.php (regenerated each build), so strip
    # the copy out of config.php right before the setup service runs `occ upgrade`.
    systemd.services.nextcloud-setup.serviceConfig.ExecStartPre = [
      (pkgs.writeShellScript "nextcloud-unpin-apps-paths" ''
        set -e
        cfg="${cfg.storagePath}/config/config.php"
        if [ ! -f "$cfg" ]; then
          exit 0
        fi
        sed -i "/^  'apps_paths' =>/,/^  ),$/d" "$cfg"
        chmod 0640 "$cfg"
      '')
    ];

    users.users.${cfg.dbUser} = {
      hashedPasswordFile = "/run/secrets-for-users/${serviceName}/dbpassHashed";
    };

    modules.nextcloud.harp = {
      enable = true;
    };
  };
}
