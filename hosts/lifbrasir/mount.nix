{...}: let
  # https://www.freedesktop.org/software/systemd/man/latest/systemd.mount.html
  lazyMount = [
    "noauto"
    "x-systemd.automount"
  ];
in {
  # docs: https://nixos.wiki/wiki/Filesystems

  fileSystems."/mnt/store-1" = {
    device = "/dev/disk/by-uuid/6e282f1d-f6a0-49cd-a6f7-45c6d18e6dfb";
    fsType = "ext4";
    options = ["nofail"] ++ lazyMount;
  };

  fileSystems."/mnt/store-2" = {
    device = "/dev/disk/by-uuid/edac87da-fcbb-42a6-924e-ecfed9a6324a";
    fsType = "ext4";
    options = ["nofail" "users"] ++ lazyMount;
  };

  # store-2 is the backup disk, only plugged in to make backups. Touching
  # /mnt/store-2 while it is unplugged (btop does on start) fails its fsck;
  # an empty OnFailure= clears failure-notify's global one, so that isn't
  # reported. enableDefaultPath = false keeps this drop-in from writing a
  # PATH, which would replace the template's (the one with fsck in it).
  systemd.services."systemd-fsck@dev-disk-by\\x2duuid-edac87da\\x2dfcbb\\x2d42a6\\x2d924e\\x2decfed9a6324a" = {
    overrideStrategy = "asDropin";
    enableDefaultPath = false;
    unitConfig.OnFailure = "";
  };
}
