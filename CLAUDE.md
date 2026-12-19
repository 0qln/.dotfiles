# CLAUDE.md

Nix flake configuring NixOS machines and home-manager users (personal dotfiles
of `0qln`).

## Layout

- `dendrites/` — the dendritic pattern: self-contained feature modules
  (`default.nix`, optional `opts.nix`), auto-collected by the flake. Preferred
  for new modules. `home/modules/` and `modules/` still hold not-yet-migrated
  modules.
- `hosts/` — per-machine NixOS configs (`lif`, `lifbrasir`, `freyja`, `gylfi`,
  `loki`, …), with `_common` shared.
- `home/` — home-manager users, themes, and unmigrated home modules.
- `profiles/` — home-manager profiles.
- `bin/` — helper scripts (`home`, `dots`, `dots-push`, `dots-update`, …), on
  PATH inside the devshell (`direnv use flake`).

## Secrets

Secrets never live in this repo. They live in the separate private flake
`~/.private` (SOPS-encrypted), pulled in through the `private` input from gitea.
To add one, invoke the `add-secret` skill.

## Rebuild

- `home switch <output>` — home-manager for a user.
- `dots switch <host>` — `nixos-rebuild` for a machine (`darwin-rebuild` on
  macOS).
- `dots-update` — `nix flake update` + commit + push.

## Architecture

### Ways a home config is built

- **NixOS** (`dots switch <host>`): the host imports its users through the
  home-manager NixOS module. This is what runs on the machines.
- **nix-darwin** (`dots switch idunn`): the same through home-manager's
  nix-darwin module, for macOS hosts (`darwinConfigurations`).
- **Standalone** (`home switch <output>`): `homeConfigurations` is every
  user × host × env × theme × profile (~720 outputs). Many combinations are
  nonsense by design (a WSL theme on a GUI host, a multi-monitor theme on a
  laptop, `oq` on lifbrasir) and are allowed to fail.
- `modules/home-manager/config.nix` feeds both. Standalone has no NixOS, so
  home modules must not read `osConfig`.
- Outputs that should evaluate: `oq-freyja-gui-foggy-forest-1`,
  `oq-loki.lif-gui-<theme>` (every theme but the WSL-only
  `windows-terminal-1`), `oq-gylfi-gui-foggy-forest-1`,
  `root-freyja-tui-foggy-forest-1`, and `darwinConfigurations.idunn`. idunn's
  standalone outputs fail by design: its apps need Homebrew casks, which only
  its nix-darwin config installs.

### Module composition

- `flake.homeModules` and `flake.nixosModules` are exported with a `key`
  (`dotfiles#homeModules.<name>`), so a module imported from several places is
  applied once.
- So a module imports what it reads or configures (themes import `fonts`,
  hyprland imports `input`, waybar imports `bluetooth`) instead of relying on
  the user to have imported it.
- Modules named `*-opts` (`hyprland-mods-opts`, `xdg-opts`, …) are added to
  every config automatically.

### Vars

- `dendrites/vars`: NixOS vars and home-manager vars, plus `network-*.nix`
  (`hosts`, `domains`) shared by both.
- Every host has `hosts/<host>/home-vars.nix` (monitors, `user.uid`); the
  standalone path imports it unconditionally.
- User paths (`vars.root`, `flake.dir`, `cloud.dir`, …) default from the home
  directory in `hm-defaults.nix`.
- App config goes to `xdg.configFile` for apps that follow XDG everywhere
  (kitty, nvim, git, lf), and to `home.file."${config.vars.appConfigHome}/…"`
  for apps that follow the platform (Electron, Rust `dirs`, Go
  `os.UserConfigDir`): `~/.config` on Linux, `~/Library/Application Support`
  on macOS.

### Hosts and themes

- Machines: `lif` (workstation), `lifbrasir` (old laptop hosting services),
  `freyja` (laptop), `loki.lif` and `loki.gylfi` (WSL), `idunn` (worksimple
  company Mac, Intune-managed). `loki` and `gylfi` are composition layers; the
  `gylfi` nixosConfiguration doesn't evaluate.
- `idunn` is `aarch64-darwin` (`hosts/idunn/system.nix`), a nix-darwin host:
  `darwinConfigurations.idunn` (`hosts/idunn/darwin.nix`) with home-manager as
  a module. A home module whose app nixpkgs can't provide for darwin asks for
  a Homebrew cask instead (`modules.homebrew.casks`); the `homebrew` dendrite
  (`darwinModules.homebrew`) installs them, and a home asking without it fails
  an assertion. Its nixosConfiguration
  doesn't evaluate. Home modules gate Linux-only parts on
  `pkgs.stdenv.hostPlatform.isLinux`.
- `devbox` is a NixOS VM (Lima, `aarch64-linux`) on idunn, set up by
  `dendrites/devbox`: what loki is under WSL, for the distrobox projects,
  reached from the Mac's VS Code over Remote-SSH. It has no sops key; its home
  secrets come from the Mac (`modules.sops.forwardFrom`). Open questions for
  the first run on the Mac are marked `todo(devbox)`.
- `hosts/lif?dendrite` needs quoting in the shell.
- Themes live in `dendrites/themes/` (NixOS + home module each); a host picks
  one. `home/themes/` is legacy and not loaded.
- The host declares hardware facts (monitors, available waybar widgets such as
  `custom/rotate-screen`); the theme arranges and styles them.

## Working with this repo

- Flakes only see files git knows about: `git add` new files before
  evaluating (`dots` runs `git add .`). Commit by explicit path, never `-a`.
- Verify a refactor by comparing derivations before and after, e.g.
  `home-manager.users.<u>.home.activationPackage.drvPath` from
  `git+file://$PWD?rev=$(git rev-parse HEAD)` against `.`.
- `nix eval` saying an output "does not provide attribute" usually hides an
  evaluation error; rerun with `--show-trace`.
- `alejandra` can reformat untouched lines and append a blank line; check the
  diff after formatting.

## Working agreements

- Ask before design decisions; don't pick one silently.
- One commit per fix.
- Leave nonsensical standalone combinations broken instead of patching them
  into working.
