# udev-uaccess-in-extrarules

**Status:** occurred

## Symptom

A device the logged-in user should reach without sudo stays `crw-------`
root-only (`Permission denied` on `/dev/hidraw*`), although the rule with
`TAG+="uaccess"` is installed. `udevadm info -q property <dev>` shows
`TAGS=:seat:` without `uaccess`.

## Root cause

NixOS writes `services.udev.extraRules` to `99-local.rules`. `uaccess` tags are
turned into ACLs by `73-seat-late.rules`, which has already run by then, so the
tag is ignored. (Rule changes also only apply to devices on add/trigger.)

## Occurred

lif — 2026-12-07 — Glorious Model O Wireless rules for `mxw`
(`hosts/lif?dendrite/glorious-model-o.nix`).

## Detection

On a host, check the generated file (the reliable test):

```bash
grep -n "uaccess" /etc/udev/rules.d/99-local.rules
```

In the repo, look for `TAG+="uaccess"` inside an `extraRules = ''…''` string
(not in `udev.packages` files or comments).

General: any rule in `extraRules` that sets a tag or property which a
lower-numbered systemd rule file consumes.

## Fix

Ship the rules as a file numbered below 73 through `services.udev.packages`:
`pkgs.writeTextDir "lib/udev/rules.d/70-<name>.rules" ''…''`. Then
`udevadm trigger --subsystem-match=<subsystem> --action=change`, or replug.
