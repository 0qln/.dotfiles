{inputs, ...}: {
  flake.nixosModules.hyprlock = {
    lib,
    config,
    ...
  }:
    with lib; let
      cfg = config.modules.hyprlock;
    in {
      config = mkIf cfg.enable {
        # https://home-manager-options.extranix.com/?query=programs.hyprlock.enable&release=release-25.11
        security.pam.services.hyprlock = {
          enableGnomeKeyring = true;
        };

        services.displayManager.sddm = {
          settings = mkIf cfg.replaceLogin {
            Autologin = {
              Session = "hyprland";
              User = cfg.defaultUser;
            };
          };
        };

        home-manager = mkIf cfg.replaceLogin {
          users.${cfg.defaultUser} = _: {
            modules.hyprlock.autostart = true;
          };
        };
      };
    };

  flake.homeModules.hyprlock = {
    config,
    lib,
    ...
  }:
    with lib; let
      cfg = config.modules.hyprlock;
    in {
      config = let
        inherit (config.modules.hyprland.input) mainMod;
        inherit (config.vars) monitors;
      in
        mkIf cfg.enable {
          # https://home-manager-options.extranix.com/?query=programs.hyprlock.enable&release=release-25.11
          programs.hyprlock = {
            enable = true;
            settings = {
              background = mkDefault [
                {
                  path = "screenshot";
                  blur_passes = 3;
                  blur_size = 8;
                }
              ];

              input-field = mkDefault [
                {
                  fade_on_empty = false;
                  monitor = monitors.devices.center.name;
                }
              ];
            };
          };

          wayland.windowManager.hyprland = {
            settings = {
              bind = [
                (config.utils.hyprLua.bind "${mainMod} + L" (config.utils.hyprLua.exec "hyprlock"))
              ];

              on = mkIf cfg.autostart [
                {
                  _args = [
                    "hyprland.start"
                    (config.utils.hyprLua.inline ''function() hl.exec_cmd("hyprlock || hyprctl dispatch exit") end'')
                  ];
                }
              ];
            };
          };
        };
    };
}
