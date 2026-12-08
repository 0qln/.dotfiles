# background-checkout-reset

**Status:** occurred

## Symptom

Uncommitted edits in `~/.dotfiles` vanish every few minutes. `git reflog` shows
`reset: moving to HEAD` entries nobody ran. Nix evaluations in that window may
also see a briefly updated `flake.lock`.

## Root cause

A periodic job ran `nix flake update` in the real checkout and then
`git reset --hard` to throw the lock change away. Its clean-tree check ran only
before the (slow) update, so edits made during it were wiped.

## Occurred

lif — 2026-12-08 — waybar `custom/nixpkgs` widget (every 300 s).

## Detection

```bash
grep -rnE "reset --hard|checkout -- |checkout \.|stash( |$)|flake update" \
  --include=*.nix --include=*.sh bin dendrites home modules hosts
```

General: anything automatic (widgets, timers, hooks, services) that writes to
the repo checkout, `flake.lock` included. Not findings: commands the user
triggers on purpose (an on-click "update the flake"), and updates that write
the lock elsewhere (`--flake "path:$tmp"`, `--output-lock-file`).

## Fix

Work on a copy: `cp flake.nix flake.lock "$tmp"` and
`nix flake update --flake "path:$tmp" …` (done in
`dendrites/waybar/modules/custom/nixpkgs.nix`).
