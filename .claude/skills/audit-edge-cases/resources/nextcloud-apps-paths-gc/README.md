# nextcloud-apps-paths-gc

**Status:** occurred

## Symptom

`nextcloud-occ upgrade` (and every other `occ` command) aborts with:

    App directory "/nix/store/<hash>-nextcloud-<ver>-with-apps/store-apps"
    not found! Please put the Nextcloud apps folder in the Nextcloud folder.
    You can also configure the location in the config.php file.

## Root cause

nixpkgs embeds the webroot *store path* into `apps_paths` (in the generated
`override.config.php`). Nextcloud's `Config::writeData()` dumps the whole merged
config back into the app-written `config.php` on any config write, so the store
path gets frozen there. Config is merged with `array_replace_recursive`, which
merges the numeric `apps_paths` array *by position* — when `config.php` holds
more entries than the override (3 vs 2, from an earlier migration), the extra
stale entry survives. Once that store path is garbage-collected
(`nix.gc --delete-older-than 30d`), the surviving entry dangles and `occ`
refuses to start.

## Occurred

lifbrasir — 2026-12-07 — nextcloud 33.0.10 → 33.0.11.

## Detection

Specific: check the *app-written* `config.php` (not the nix-managed
`override.config.php` symlink) for store paths, and confirm each still resolves:

```bash
grep -n "apps_paths\|/nix/store" "$storagePath/config/config.php"
ls -d /nix/store/<hash>-nextcloud-<ver>-with-apps   # each referenced path
```

General (the class to hunt for elsewhere): any program that persists a
`/nix/store/…` path into its **own** stateful config — a file it writes, not one
nix regenerates on activation — will break the same way after a rebuild + GC.
Container images (`ghcr.io/…`) and fontconfig are immune: they live outside the
store, or resolve by name.

## Fix

- Immediate: strip `apps_paths` out of `config.php` — `override.config.php` is
  authoritative and regenerated each build:

  ```bash
  sed -i "/^  'apps_paths' =>/,/^  ),$/d" "$storagePath/config/config.php"
  ```

- Permanent: `modules/nextcloud/default.nix` adds an `ExecStartPre` on
  `nextcloud-setup.service` that strips `apps_paths` from `config.php` right
  before `occ upgrade` runs.
