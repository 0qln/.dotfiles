# local-db-without-unit-dependency

**Status:** occurred

## Symptom

After a reboot where the database starts slowly (crash recovery, big
migration), a service fails with "No such file or directory" on the database
socket, e.g. Nextcloud's `SQLSTATE[HY000] [2002]`. Restarting it by hand works.

## Root cause

nixpkgs only orders a service after its database when the module creates the
database itself (`database.createLocally = true`). With `createLocally = false`
and a database on the same host, nothing orders them: the service usually wins
the race only because the database is fast. Some modules order without
requiring (`After=postgresql.target`, no `Requires=`), which starts the service
even when the database never comes up.

## Occurred

lifbrasir — 2026-12-22 — `nextcloud-setup` ran before mysql finished crash
recovery (fixed in 6820035). vikunja had `After=` without `Requires=`
(191d539).

## Detection

```bash
grep -rnE "createLocally = false|database\.(type|host)|dbtype|dbhost" \
  --include=*.nix dendrites modules hosts
```

For each hit where the database runs on the same host, evaluate the unit and
check it has both `After=` and `Requires=` on `mysql.service` /
`postgresql.target`:

```bash
nix eval --raw '.#nixosConfigurations.<host>.config.systemd.units."<unit>.service".text' \
  | grep -E '^(After|Requires)='
```

General: any service talking to a local database, socket or daemon through
config rather than through the module that provides it.

## Fix

`systemd.services.<unit> = { after = ["mysql.service"]; requires = ["mysql.service"]; };`
in the module that configures the service.
