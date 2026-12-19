{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.devbox-opts = {...}: {
    options.modules.devbox = {
      enable = mkEnableOption "devbox, the NixOS VM (hosts/devbox) for the distrobox projects on macOS";
    };
  };
}
