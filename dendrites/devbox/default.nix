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
