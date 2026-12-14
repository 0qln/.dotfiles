{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.nixosModules.hyprlock-opts = {...}: {
    options.modules.hyprlock = {
      enable = mkOption {
        description = "Whether to enable hyprlock.";
        type = types.bool;
        default = true;
      };

      # if you use this, gnome-keyring will not unlock automatically on login.
      # todo: find a solution for that.
      replaceLogin = mkOption {
        description = "Whether to replace the login screen with hyprlock.";
        type = types.bool;
        default = true;
      };

      defaultUser = mkOption {
        type = types.str;
        description = "The default user.";
      };
    };
  };

  flake.homeModules.hyprlock-opts = {...}: {
    options.modules.hyprlock = {
      enable = mkEnableOption "hyprlock";
      autostart = mkEnableOption "automatically execute on startup";
    };
  };
}
