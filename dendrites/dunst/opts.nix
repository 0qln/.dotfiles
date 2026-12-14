{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.dunst-opts = {...}: {
    options.modules.dunst = {
      enable = mkEnableOption "dunst";
      settings = mkOption {
        type = types.attrs;
      };
    };
  };
}
