# Architecture

How this flake is modeled: where a piece of config belongs, and who decides.
CLAUDE.md has the mechanics (outputs, keys, commands); this is the model they
serve. Read it before adding, moving or splitting modules.

## Hosts choose, dendrites implement

**A host** (`hosts/<host>`) is a machine you switch: `dots switch <host>`
(NixOS, nix-darwin) or `home switch <output>` (standalone). It declares
hardware facts (monitors, which waybar widgets exist, the uid) and chooses
features: which ones are on, which theme, which backend. It does not implement
them, and it doesn't restate values a feature already sets.

**A composition layer** is a host directory others build on, to bring Nix
config to a platform: `loki` turns WSL into a NixOS machine for Windows, and
`loki.<host>` (`loki.lif`, `loki.gylfi`) customizes it for the Windows machine
it runs on. `gylfi` is one too.

**A dendrite** (`dendrites/<feature>`) owns a feature completely: its options,
its NixOS, nix-darwin and home modules, and its platform alternatives. A value
lives in exactly one place. When another platform or layer needs the same
value, the dendrite gets a module for that platform sharing it, e.g. the nix
dendrite's experimental features feed both `nixosModules.nix` and
`darwinModules.nix`.

**Machines that are part of a feature are not hosts.** The devbox VM on macOS
is how the devbox feature works there, not a machine of its own: the feature's
backend generates it from the configuration of the host that owns it. Only
real machines and composition layers go in `hosts/`.

## Platform alternatives live with the feature

Whatever a feature needs per platform sits in its own module, chosen by
`pkgs.stdenv.hostPlatform`, not in the host:

- GIMP: the nixpkgs package on Linux, a Homebrew cask on macOS.
- VS Code: a distrobox container on NixOS (extensions patch VS Code, and the
  nix store is read-only), a cask on macOS.
- wallust: a systemd service on Linux, a launchd agent on macOS.
- App config: `xdg.configFile` for apps that follow XDG everywhere,
  `vars.appConfigHome` for apps that follow the platform's convention.

A platform without a counterpart gets nothing, not a stub. A gap that's still
to be filled is a todo next to where the host would turn it on.

## System and home

There are two layers, and they only look one way:

- **System** (NixOS, nix-darwin) may read and configure its users' homes:
  `home-manager.sharedModules`, and reading `config.home-manager.users.*`.
- **Home** never reads the system (`osConfig`), so the same home builds
  standalone, without NixOS.

## Needs across modules are options, and missing providers fail

When a module needs something another module or layer provides, it asks
through an option, the provider collects the requests, and an assertion fails
the build when no provider is there:

- Home modules ask for Mac apps in `modules.homebrew.casks`;
  `darwinModules.homebrew` installs them and marks the homes as served; a home
  asking without it fails its assertion.
- A host asks for dev projects in `modules.devbox.projects`; the devbox
  backend for its platform provides somewhere to run them.

Silently skipping a feature because its provider is missing is a bug: the build
should say what's missing and where it comes from.

## Themes style, hosts enable

A theme declares looks: colors, fonts, wallpapers, the styling of components.
The host picks the components and backends (hyprland, waybar, the wallpaper
backend, …) and the theme styles whatever is there. The exceptions are what a
theme can't exist without: its fonts and wallust.

## Features with backends

When a feature runs differently per platform, the dendrite keeps the
platform-independent part and puts the rest in `backends/<backend>`:

    dendrites/<feature>/
      default.nix            options, the shared part
      projects/<name>/       (devbox) what the feature runs
      backends/<backend>/    how it runs on one platform

## devbox

Run and debug a project's development environment without installing its
packages and services on the host: each project is a distrobox container
(image, setup script, wrapper, VS Code workspace) on a Linux system.

- The host chooses projects: `modules.devbox.projects.<name>.enable`, at the
  system level, which also turns on the project's home side.
- A project declares its container (`modules.devbox.containers.<name>`: name,
  image, volumes, which of the host's ssh, git and gh config to copy in), and
  the core writes `distrobox.ini` and the copies. The project brings what's
  its own: the setup script, wrappers, the VS Code workspace. A container only
  gets the config it asks for.
- Where the Linux comes from depends on the platform:

  | Host | Linux for the containers | VS Code reaches it via |
  |---|---|---|
  | Linux | the host itself | native |
  | Windows (`loki.<host>`) | loki's WSL NixOS | Remote-WSL |
  | macOS | a Lima VM running NixOS (`backends/lima`) | Remote-SSH |

- On macOS the VM is a NixOS configuration the flake generates from the Mac's
  config (`nixosConfigurations."<mac>-devbox"`), with the projects the Mac
  chose. It has no sops key; its home secrets are the Mac's, shared into the
  VM (`modules.sops.forwardFrom`).

devbox is not a way to bring Nix config to a platform; loki is. The VS Code
container on NixOS is not a devbox project either: it's a workaround for VS
Code itself.

## Secrets

Secrets live in the private flake `~/.private`, never here. A machine
decrypts them itself (an age key file, or a YubiKey), except where a machine
can't hold a key: the devbox VM takes the Mac's decrypted secrets instead.

## Before building

Where something lives and who chooses it are design decisions: ask before
making them, and don't pick one silently.
