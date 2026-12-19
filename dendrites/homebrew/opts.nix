# In every home: modules ask for Mac apps nixpkgs can't provide here, and the
# homebrew dendrite (nix-darwin) installs them. A home asking for casks
# without it fails to build, instead of quietly lacking the apps.
{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.homebrew-opts = {config, ...}: let
    cfg = config.modules.homebrew;
  in {
    options.modules.homebrew = {
      enable = mkOption {
        type = types.bool;
        default = false;
        internal = true;
        description = "Set by darwinModules.homebrew: this home's system installs its casks.";
      };
      casks = mkOption {
        type = types.listOf types.str;
        default = [];
        example = ["gimp"];
        description = "Homebrew casks this home needs: Mac apps nixpkgs can't provide.";
      };
    };

    config.assertions = [
      {
        assertion = cfg.casks == [] || cfg.enable;
        message = ''
          modules.homebrew: this home needs the Homebrew casks
          ${concatStringsSep ", " cfg.casks}, but its system doesn't install
          them (darwinModules.homebrew). Build it through its nix-darwin
          config, or turn the modules that ask for them off.
        '';
      }
    ];
  };
}
