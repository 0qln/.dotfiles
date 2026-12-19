# devbox: run and debug projects' development environments without installing
# their packages and services on the host. Each project (projects/<name>) is a
# distrobox container on a Linux system; the host chooses projects, and where
# that Linux comes from depends on the platform (see ARCHITECTURE.md):
#
#   Linux, and loki's WSL NixOS   the host itself
#   macOS                         a Lima VM running NixOS (backends/lima)
#
# The flake only collects top-level dendrites, so this one brings its own.
{
  inputs,
  self,
  ...
}:
with inputs.nixpkgs.lib; let
  # The host's choice, the same on every platform.
  options.modules.devbox = {
    user = mkOption {
      type = types.str;
      example = "oq";
      description = "The user whose home holds the projects.";
    };
    projects = mkOption {
      type = types.attrsOf (types.submodule {
        options.enable = mkEnableOption "this devbox project";
      });
      default = {};
      example = {odoo.enable = true;};
      description = "Projects to run, by name: dendrites/devbox/projects/<name>.";
    };
  };

  enabledProjects = cfg: attrNames (filterAttrs (_: p: p.enable) cfg.projects);
in {
  imports = [
    ./projects/odoo
    ./projects/kimai
    ./projects/checkmk
    ./backends/lima
  ];

  # What every project's container needs, in the home that holds them: its
  # section in distrobox.ini, and the host's config it asks to be copied in.
  # The project itself brings the rest (setup-container.sh, wrappers, the
  # VS Code workspace).
  flake.homeModules.devbox = {config, ...}: let
    cfg = config.modules.devbox;
    home = config.home.homeDirectory;

    # what a container may ask for, and where it goes in the container's home
    shareable = {
      ssh = {
        source = "${home}/.ssh";
        dest = ".ssh";
      };
      git = {
        source = "${config.xdg.configHome}/git";
        dest = ".config/git";
      };
      gh = {
        source = "${config.xdg.configHome}/gh";
        dest = ".config/gh";
      };
    };

    section = c:
      ''
        [${c.name}]
        image=${c.image}
        pull=true
        home=${c.home}
      ''
      + concatMapStrings (v: "volume=${v}\n") c.volumes
      + ''

        init_hooks=${c.home}/setup-container.sh
      '';

    copies = project: c:
      listToAttrs (map (share:
        nameValuePair "${project}-distrobox-config_${share}" (config.utils.mkCopy {
          inherit (shareable.${share}) source;
          destPath = "${c.home}/${shareable.${share}.dest}";
          newMode = "700";
          deps = ["mutableFileGeneration" "writeBoundary"];
        }))
      c.shares);
  in {
    imports = [
      self.homeModules.distrobox
    ];

    options.modules.devbox.containers = mkOption {
      type = types.attrsOf (types.submodule ({config, ...}: {
        options = {
          name = mkOption {
            type = types.str;
            description = "The distrobox container's name.";
          };
          image = mkOption {
            type = types.str;
            default = "docker.io/library/ubuntu:24.04";
          };
          home = mkOption {
            type = types.str;
            default = "${home}/.distrobox/${config.name}";
            description = "The container's home, where the project keeps its files.";
          };
          volumes = mkOption {
            type = types.listOf types.str;
            default = [];
            example = ["/srv/plugins:/srv/plugins"];
          };
          shares = mkOption {
            type = types.listOf (types.enum (attrNames shareable));
            default = [];
            description = "The host's config copied into the container's home on every switch.";
          };
        };
      }));
      default = {};
      description = "The projects' distrobox containers, by project.";
    };

    config = mkIf (cfg.containers != {}) {
      # the init hook is every project's setup-container.sh
      home.file.".config/distrobox/distrobox.ini".text =
        concatStringsSep "\n" (map section (attrValues cfg.containers));

      home.activation = mkMerge (mapAttrsToList copies cfg.containers);
    };
  };

  # Linux: the containers run on the host itself.
  flake.nixosModules.devbox = {config, ...}: let
    cfg = config.modules.devbox;
    projects = enabledProjects cfg;
  in {
    inherit options;

    imports = [
      self.nixosModules.distrobox
    ];

    config = mkIf (projects != []) {
      modules.distrobox.enable = true;

      home-manager.users.${cfg.user} = {
        imports = map (name: self.homeModules."devbox/${name}") projects;
        modules.devbox.projects = genAttrs projects (_: {enable = true;});
      };
    };
  };

  # macOS: the containers run in a Lima VM (backends/lima). The flake makes
  # its NixOS configuration, "<host>-devbox", from this config.
  flake.darwinModules.devbox = {
    config,
    host-name,
    ...
  }: let
    cfg = config.modules.devbox;
  in {
    inherit options;

    config = mkIf (enabledProjects cfg != []) {
      home-manager.users.${cfg.user} = {
        imports = [self.homeModules."devbox/lima"];
        modules.devbox.lima = {
          enable = true;
          guest = "${host-name}-devbox";
        };
      };
    };
  };
}
