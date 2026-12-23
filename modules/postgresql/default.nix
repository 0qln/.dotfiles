{
  pkgs,
  config,
  lib,
  ...
}:
with lib; let
  cfg = config.modules.postgresql;
in {
  options.modules.postgresql = {
    enable = mkEnableOption "postgresql";
    serviceDataDir = mkOption {
      type = types.str;
      default = "/mnt/store-1/services/postgresql";
    };
  };

  config = mkIf cfg.enable {
    services.postgresql = {
      enable = true;
      dataDir = cfg.serviceDataDir;
    };

    # A glibc update can change how text sorts. Postgres then refuses to copy
    # template1 (so postgresql-setup's ensureDatabases fails, and everything
    # needing it), and indexes on text may be ordered wrong. Rebuild them and
    # record the new version, only for databases whose version changed.
    # REINDEX before REFRESH: refreshing alone silences the check but leaves
    # the wrong order in place. template0 takes no connections and is skipped.
    systemd.services.postgresql-collation-refresh = {
      description = "Rebuild indexes of databases whose collation version changed";
      after = ["postgresql.service"];
      requires = ["postgresql.service"];
      before = ["postgresql-setup.service"];
      requiredBy = ["postgresql-setup.service"];
      path = [config.services.postgresql.finalPackage];
      serviceConfig = {
        Type = "oneshot";
        User = "postgres";
      };
      script = ''
        set -o pipefail
        psql -d postgres -Atc "
          select datname from pg_database
          where datallowconn
            and datcollversion is distinct from pg_database_collation_actual_version(oid)
        " | while IFS= read -r db; do
          echo "collation version of $db changed: rebuilding its indexes"
          psql -v ON_ERROR_STOP=1 -d "$db" \
            -c "REINDEX DATABASE \"$db\";" \
            -c "ALTER DATABASE \"$db\" REFRESH COLLATION VERSION;"
        done
      '';
    };

    # ensure files exist with respective permissions
    # docs: https://www.freedesktop.org/software/systemd/man/latest/tmpfiles.d.html#
    # helpful for debugging tmpfiles.d: https://discourse.nixos.org/t/systemd-tmpfiles-does-not-create-files-and-directories/48422/2?u=0qln
    systemd.tmpfiles.rules = [
      "d ${dirOf cfg.serviceDataDir} 0755 root root - -"
      "d ${cfg.serviceDataDir} 0700 postgres postgres - -"
    ];
  };
}
