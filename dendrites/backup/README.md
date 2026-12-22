# Restoring from a backup

Each disk in `modules.backup.disks` holds a restic repository
(`<mountPoint>/restic`, e.g. `/mnt/store-2/restic`). Snapshots store absolute
paths (`/mnt/store-1/services/immich/…`, `/var/lib/nixos/…`) with numeric
owners.

## The password

On the host itself, once it's deployed: `/run/secrets/backup/password`.

Anywhere else (the host is gone): it is in `~/.private`, encrypted for the
host and both YubiKeys. With a YubiKey plugged in and a clone of `~/.private`:

```bash
cd ~/.private
sops -d hosts/lifbrasir/secrets/backup/restic-password > /run/user/$UID/restic-pw
export RESTIC_PASSWORD_FILE=/run/user/$UID/restic-pw   # tmpfs, gone on reboot
```

## Looking around

```bash
export RESTIC_REPOSITORY=/mnt/store-2/restic
export RESTIC_PASSWORD_FILE=/run/secrets/backup/password   # or see above
nix shell nixpkgs#restic   # if restic isn't installed

restic snapshots
restic ls latest /mnt/store-1/services/vaultwarden
restic diff <older-id> latest            # what changed between two runs
restic check --read-data-subset=5%       # verify part of the stored data
```

Browse a snapshot like a directory (needs FUSE):

```bash
mkdir -p /tmp/restic && restic mount /tmp/restic   # Ctrl-C to unmount
```

## Restoring single files

Restore next to the original first, compare, then move it into place:

```bash
restic restore latest --target /tmp/restore \
  --include /mnt/store-1/services/nextcloud/data/<user>/files/<path>
```

## Restoring a service or everything

Services must be stopped while their files are replaced. Stopping the data
mount stops all of them:

```bash
systemctl stop 'mnt-store\x2d1.mount'
ls /mnt/store-1 >/dev/null                 # mounted again, services stay off

# one service:
restic restore latest --target / --include /mnt/store-1/services/vaultwarden
# everything:
restic restore latest --target / --include /mnt/store-1

systemctl start multi-user.target          # or reboot
```

Databases (`services/postgresql`, `services/mysql`) are copied as files while
stopped, so they restore as they were, but only into the same major version
(postgres 16 today). Restore them together with the services that use them.

## Onto a fresh install

1. Install NixOS and deploy the host's configuration as usual.
2. Before starting services on restored data, compare owners: the uids NixOS
   assigned dynamically live in `/var/lib/nixos/uid-map` (and `gid-map`).

   ```bash
   restic dump latest /var/lib/nixos/uid-map | diff - /var/lib/nixos/uid-map
   ```

   If they differ, either restore `/var/lib/nixos` and redeploy *before* the
   services first start, or `chown -R` each service's directory to its new
   user after restoring.
3. Restore as above.

## Not in the backup

Excluded because they're regenerated: immich thumbnails and encoded videos,
nextcloud previews, docker images and layers. Docker re-pulls images on start;
immich and nextcloud rebuild their previews in background jobs (slow on
lifbrasir, but nothing is lost).
