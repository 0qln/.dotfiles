# Root and `/nix/store` of `lifbrasir` on its SSD

## Goal

`lifbrasir` boots from and runs its root filesystem (`/`, `/nix/store`,
`/var`) on the internal SSD. The service data stays on store-1. The HDD stays
untouched as the fallback until the SSD has run for a while.

## Benefit

Root and swap are on a spinning 2.5" HDD today. Everything that touches them
is slow: boot, builds (the cache-builder), every service start that reads its
closure from the store, journald, and swapping, which stalled nextcloud's cron
behind immich in December. The SSD makes all of that random I/O cheap.

Not a goal: moving service data (store-1) or encrypting anything.

## Facts (2026-12-23)

Device names (`sda`/`sdb`) swap between boots, so everything below uses
`/dev/disk/by-id`.

- SSD: `ata-SAMSUNG_MZNLN128HAHQ-000H1_S3T8NA1M144457`, 119 GB, empty GPT
  without partitions. SMART passed, 95 % wear left, no reallocated or
  uncorrectable sectors.
- HDD: `ata-WDC_WD10SPZX-60Z10T0_WD-WXN1AA8P4X34`, 931 GB:
  part 1 ESP 1 GB at `/boot` (112 MB used), part 2 ext4 `/` (75 GB used),
  part 3 swap 8.8 GB.
- Of the 75 GB on `/`: about 63 GB `/nix`, 6.5 GB `/var`, 5 GB `/root`
  (1 GB of it `.cache`). 53 669 store paths, weekly GC deleting what's older
  than 30 days (`dendrites/nix`).
- Bootloader: systemd-boot 262 on UEFI (Insyde), Secure Boot off,
  `canTouchEfiVariables = true`.
- State on `/` that isn't in the config: `/var/lib` (uid maps in
  `/var/lib/nixos`, acme, redis, immich ML cache, …), the sops age key
  `/root/.config/sops/age/keys.txt`, the ssh host keys in `/etc/ssh`,
  `/etc/machine-id`. WiFi is unmanaged and ethernet needs no stored profile.
- `hosts/lifbrasir/hardware-configuration.nix` mounts `/`, `/boot` and swap by
  UUID.

## Decisions

1. **Method: `nixos-install` onto the SSD, plus copying the state.** It gives a
   clean store holding only the current system, not 63 GB of history, and
   installs the bootloader onto the SSD's ESP. The alternative, `rsync` of the
   whole root, copies the old store too and needs the nix database at rest.
2. **Layout:** ESP 1 GB (vfat, label `LBR-BOOT`) and the rest ext4 (label
   `lifbrasir-root`), holding the whole system (`/nix`, `/var`, `/root`).
   Splitting `/var` onto the HDD would save 6.5 GB and put its random writes
   (journald, redis, immich's ML cache) back on the slow disk. Swap is an 8 GB
   swap file on the SSD (`swapDevices = [{device = "/var/lib/swapfile"; size =
   8192;}]`), behind zram.
3. **Mount by label**, so the config can be written before the partitions
   exist, and no HDD partition carries those labels.
4. **Drop the HDD swap partition** from the config. Swapping to a spinning
   disk is what we're getting away from.
5. **Space guard for the store:** `nix.settings.min-free`/`max-free` in the
   host (e.g. 10 GB / 25 GB), so a full SSD triggers a GC during builds instead
   of failing them. Machine-sized, so it goes in `hosts/lifbrasir`.
6. **The HDD afterwards:** left alone for at least two weeks as the fallback.
   Then it's wiped and becomes a nightly backup target in `modules.backup`
   (a second disk, on a timer instead of plugging in). Being internal SATA, it
   has no USB power problem and is always there. At 931 GB it can't hold the
   full backup (817 GB and growing), so it gets what matters and changes
   often: databases, vaultwarden, gitea, nextcloud's documents. Photos and big
   media stay on store-2 only. Whether the nightly run stops the services
   (minutes of downtime) or dumps the databases instead is decided then.

## Preconditions

- The store-2 backup is verified (`restic check`, a test restore).
- `private` can be fetched: the Fritzbox forwards port 22 to `.50` again, or
  use the `GIT_SSH_COMMAND` redirect to `192.168.178.50:2222`.
- Someone at the laptop, for the firmware boot menu if the SSD doesn't come up.
- About an hour where the services may be down.

## Steps

0. **Config, on a branch** (`ssd`), not deployed to the running system:
   `fileSystems."/".device = "/dev/disk/by-label/lifbrasir-root"`,
   `fileSystems."/boot".device = "/dev/disk/by-label/LBR-BOOT"`, the HDD swap
   partition replaced by the swap file, `min-free`/`max-free` added. Check it
   evaluates.
1. **Partition and format** (wipes only the SSD):
   ```bash
   nix shell nixpkgs#gptfdisk nixpkgs#dosfstools
   ssd=/dev/disk/by-id/ata-SAMSUNG_MZNLN128HAHQ-000H1_S3T8NA1M144457
   sgdisk -Z $ssd
   sgdisk -n1:0:+1G -t1:ef00 -n2:0:0 -t2:8300 $ssd
   mkfs.vfat -F32 -n LBR-BOOT $ssd-part1
   mkfs.ext4 -L lifbrasir-root $ssd-part2
   mount $ssd-part2 /mnt/ssd && mkdir /mnt/ssd/boot && mount $ssd-part1 /mnt/ssd/boot
   ```
2. **Stop what writes to the state:**
   `systemctl stop 'mnt-store\x2d1.mount'` (all services on store-1), and the
   redis instances, the cache-builder, harmonia and nix-cache-push.
3. **Copy the state before installing**, so the install finds the old uid
   maps and keeps every uid:
   ```bash
   rsync -aHAX /var/lib/ /mnt/ssd/var/lib/
   rsync -aHAX /root/ /mnt/ssd/root/ --exclude .cache
   mkdir -p /mnt/ssd/etc/ssh && cp -a /etc/ssh/ssh_host_* /mnt/ssd/etc/ssh/
   cp -a /etc/machine-id /mnt/ssd/etc/
   rsync -aHAX /var/log/journal/ /mnt/ssd/var/log/journal/   # optional
   ```
4. **Install** from the `ssd` branch:
   ```bash
   nixos-install --flake .#lifbrasir --root /mnt/ssd --no-root-passwd
   ```
   It copies the closure from the local store and runs `bootctl install` on
   `/mnt/ssd/boot`, which puts a firmware entry for the SSD first.
5. **Check before rebooting:** `bootctl --esp-path=/mnt/ssd/boot status`, that
   `/mnt/ssd/etc/ssh` and `/mnt/ssd/var/lib/nixos/uid-map` match the old ones,
   and `df -h /mnt/ssd` (it should be well under 119 GB).
6. **Reboot**, then check: `findmnt /` shows the SSD's `lifbrasir-root`,
   `systemctl --failed` is empty, VPN and services work, `id immich` is still
   981.
7. **Merge `ssd` into master** once it runs, so the next `dots switch` doesn't
   point back at the HDD.

## Fallback

The HDD keeps its untouched old system and its own ESP. If the SSD doesn't
boot, pick the HDD in the firmware boot menu (HP: Esc, then F9). If its
firmware entry got replaced, choose "boot from file" and
`\EFI\systemd\systemd-bootx64.efi` (or `\EFI\BOOT\BOOTX64.EFI`) on the HDD's
ESP. The old system mounts store-1 as before. Uids are unchanged, so its
services run on the newer data. Don't `dots switch` it to the `ssd` branch.

## Risks

- **Space:** 119 GB against a store that reached 63 GB with 30 days of
  history. The fresh install starts far below that, and `min-free`/`max-free`
  catches a cache-builder burst. Watch `df` for the first weeks.
- **Forgotten state:** anything outside `/var/lib`, `/root`, `/etc/ssh` and
  `machine-id` that isn't in the config. The HDD still has it during the two
  weeks, and the copy can be repeated.
- **Firmware entry:** both ESPs install systemd-boot as "Linux Boot Manager".
  The fallback above covers the firmware forgetting the HDD.
