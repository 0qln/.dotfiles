# home-module-reads-osconfig

**Status:** occurred

## Symptom

Standalone `homeConfigurations` fail with `expected a set but found null` at a
home module that reads `osConfig.…`; the same user evaluates fine under NixOS.

## Root cause

`osConfig` is the NixOS config, which only exists when home-manager runs as a
NixOS module. In standalone `homeManagerConfiguration` it's `null`.

## Occurred

All standalone outputs — 2026-12-08 — `home/modules/ssh` read
`osConfig.vars.hosts.lifbrasir.vpnFqdn`.

## Detection

```bash
grep -rnw "osConfig" --include=*.nix home dendrites profiles
```

Any hit in a home module (not a NixOS module) is a finding, unless guarded by
`osConfig != null`.

## Fix

Read the value from home-manager's own config instead. For shared data, make it
part of both vars modules (as `dendrites/vars/network-*.nix` did for `hosts` and
`domains`).
