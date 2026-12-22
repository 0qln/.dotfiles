# data-on-nofail-mount-without-requiresmountsfor

**Status:** occurred

## Symptom

When a data disk is missing or broken, services keep starting against it and
loop: `mkdir: cannot create directory '/mnt/…': Input/output error`, one
failure notification per restart. Stopping the disk's mount doesn't stop
them.

## Root cause

A `nofail` (often also `x-systemd.automount`) mount doesn't hold up boot, and
nothing tells systemd which services need it. Without
`RequiresMountsFor=<data dir>`, a service starts whether or not the disk is
there, and stopping the mount leaves it running.

## Occurred

lifbrasir — 2026-12-22 — store-1 dropped off USB. Only mysql and postgres
(whose nixpkgs modules set it) had the dependency. Added for every service on
store-1 in 41e8456.

## Detection

Find the `nofail` mounts, then every service whose data dir defaults to or is
set under one of them:

```bash
grep -rn "nofail" --include=*.nix hosts
grep -rnE "\"/mnt/[^\"]*\"" --include=*.nix dendrites modules hosts
```

For each such service, check the evaluated unit has
`RequiresMountsFor=<its data dir>`:

```bash
nix eval --raw '.#nixosConfigurations.<host>.config.systemd.units."<unit>.service".text' \
  | grep RequiresMountsFor
```

General: any service, timer job or container bind mount whose state lives on a
mount that isn't `/`.

## Fix

`systemd.services.<unit>.unitConfig.RequiresMountsFor = [<data dir>];` in the
module that owns the data dir, so it follows wherever the host puts it.
