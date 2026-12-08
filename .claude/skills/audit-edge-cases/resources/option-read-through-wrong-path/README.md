# option-read-through-wrong-path

**Status:** occurred

## Symptom

`attribute '<x>' missing` in a theme or module, but only in outputs nobody
builds, so it goes unnoticed; meanwhile a host setting has no effect.

## Root cause

Code reads an option through a path that doesn't exist
(`config.modules.waybar.left` instead of `config.modules.waybar.modules.left`),
or an option is set on a host but nothing reads it. Unused modules and themes
don't evaluate, so neither fails anywhere visible.

## Occurred

2026-12-08 — themes autumn-1, cogecha-1_uneasy-flowers and idekanymore read
`config.modules.waybar.{left,center,right}`; the hosts' `modules.waybar.modules`
was read by nothing.

## Detection

Evaluate the reference outputs listed in `CLAUDE.md` (Architecture → Two ways a
home config is built), including every theme:

```bash
for t in $(ls dendrites/themes); do
  nix eval --raw ".#homeConfigurations.\"oq-loki.lif-gui-$t\".activationPackage.drvPath"
done
```

## Fix

Fix the path, or delete the setting nobody reads.
