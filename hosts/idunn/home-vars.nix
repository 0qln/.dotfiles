{
  config,
  flake,
  ...
}: let
  gui = config.settings.uiEnv == "gui";
in {
  imports = [
    flake.homeModules.desktoppr
    flake.homeModules.devbox
    flake.homeModules.vscode
  ];

  # The desktop this host runs; the theme styles it.
  modules.desktoppr.enable = gui;

  # odoo, kimai and checkmk run in the devbox VM (hosts/devbox), reached with
  # VS Code's Remote-SSH.
  modules.devbox.enable = true;
  modules.vscode.enable = true;
  # todo: window manager: aerospace (or yabai + skhd), borders: jankyborders
  # todo: bar: sketchybar
  # todo: launcher (and vja quick-add): raycast or choose-gui
  # todo: default apps (what xdg mime does on linux): duti
  # todo: apps without a darwin build of the linux pick: iina (vlc),
  #       libreoffice-bin (libreoffice), zathura without the mime default,
  #       bandwhich (nethogs)

  # A worksimple company device.
  settings.enableWorkSimple = true;

  # Decrypt with the YubiKey, so no age key lives on the company Mac.
  modules.sops.yubikey.enable = true;

  private.secrets.ssh = {
    server = true;
    work = true;
    work-devops = true;
  };

  vars = {
    # macOS gives the first user uid 501.
    user.uid = 501;

    monitors = {
      devices = {
        center = {
          name = "<builtin>";
          dim = {
            s = 1.0;
            h = 1080;
            w = 1920;
          };
          workspaces = [1 2 3 4 5 6 7 8 9];
        };
      };

      arrangement = {
        byPictogram = "-";
      };
    };
  };
}
