# oci-container-not-bound-to-docker

**Status:** occurred

## Symptom

`systemctl stop docker` comes back to a running docker seconds later, and
failure-notify reports `docker-<name>.service failed` (exit 137). Anything
that relies on docker being stopped (a backup, a disk swap) runs with docker
writing.

## Root cause

nixpkgs' `virtualisation.oci-containers` orders containers after
`docker.service` but doesn't bind them to it. Stopping docker kills the
container, its unit fails, `Restart=on-failure` starts it again, and the
`docker` CLI in its start script socket-activates docker back up.

## Occurred

lifbrasir — 2026-12-22 — `docker-appapi-harp` (nextcloud's HaRP) restarted
docker while store-1 was being prepared for a backup. Fixed for every
container in `modules/docker` (ee7449c).

## Detection

```bash
grep -rn "oci-containers" --include=*.nix dendrites modules hosts
```

Every module defining containers with the docker backend must enable
`modules.docker` (which adds `PartOf=`/`Requires=docker.service` to all of
them). Check the evaluated unit:

```bash
nix eval --raw '.#nixosConfigurations.<host>.config.systemd.units."docker-<name>.service".text' \
  | grep -E '^(PartOf|Requires)='
```

General: any unit that talks to a socket-activated daemon and restarts on
failure, without being tied to the daemon's lifetime.

## Fix

`modules.docker.enable = true;` in the module that defines the container.
