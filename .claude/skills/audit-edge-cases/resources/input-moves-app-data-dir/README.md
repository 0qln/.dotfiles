# input-moves-app-data-dir

**Status:** occurred

## Symptom

After a switch, nix-managed app settings (prefs, `user.js`, mods) have no
effect; the app keeps its old state. Nix wrote fresh, never-opened profile
folders somewhere the app doesn't read.

## Root cause

A flake input changed the default config/profile directory (zen-browser:
`~/.zen` → `~/.config/zen`), but the app keeps using the legacy directory as
long as it exists.

## Occurred

lif — 2026-12-08 — zen-browser flake; fixed by moving the profile to
`~/.config/zen`.

## Detection

For apps whose profile home-manager generates (Firefox, Zen, …), compare the
directory home-manager writes to with the one the running app opens:

```bash
readlink ~/.config/zen/profiles.ini      # nix-managed location
ls -d ~/.zen ~/.mozilla 2>/dev/null      # legacy dirs that take precedence
```

Also suspect it after any input update when nix-managed settings stop applying.

## Fix

Either point the module back (`programs.<app>.configPath`) or migrate the data
to the new location, with the app closed and a backup of the old directory.
