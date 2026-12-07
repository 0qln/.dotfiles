---
name: audit-edge-cases
description: Audit this NixOS/home-manager dotfiles repo for known high-impact edge cases. Each entry under resources/ is one past (or anticipated) bug; the skill walks them and applies their Detection step. Use when asked to audit, sweep for known-bug patterns before or after a change, or after hitting a surprising failure so it gets recorded for next time.
---

# Audit edge cases

Turns rare-but-severe bugs into a checklist. Each bug we've hit — or know is a
risk — is one folder under `resources/`. Running this skill walks them all and
checks whether any instance is currently present in the repo.

## Run an audit

1. List `resources/` (ignore `_template/`).
2. For each entry, read its `README.md`.
3. Apply its **Detection** section against the current repo — usually a grep
   for a pattern, or a check of a specific file.
4. Report each entry as **clean**, **present**, or **not-applicable**, with
   `file:line` evidence. The **Detection** section deliberately describes the
   *general* pattern to hunt for, not just the one module it first happened in.

## Record a new edge case

After you hit a bug that fits the profile (rare, high-impact, non-obvious),
capture it before you forget:

1. `cp -r resources/_template resources/<kebab-case-slug>`
2. Fill in the `README.md` schema. The two sections that matter most are
   **Detection** (how an agent finds the next instance) and the *generalized*
   form of the pattern inside it.
3. Keep it short — the point is future *detection*, not a post-mortem.

The folder *is* the entry: every sibling of `_template/` under `resources/` is
one bug, and the audit treats them all uniformly.
