{
  config,
  lib,
  inputs,
  flake,
  ...
}: let
  cfg = config.settings;
in
  with lib; {
    options.settings = {
      enable = config.utils.mkEnableOption "settings" true;
      uiEnv = mkOption {
        type = types.enum (import ./envs.nix);
        default = "tui";
        description = "Directs what stuff is installed. (e.g. firefox browser for gui enviromnets)";
      };
      enableWorkSimple = mkEnableOption "work simple stuff";
    };

    imports =
      [
        inputs.private.homeModules."oq"
      ]
      ++ [
        flake.homeModules.nix
        flake.homeModules.bluetooth
        flake.homeModules.utils
        flake.homeModules.vars
        flake.homeModules.fonts
        flake.homeModules.xdg
        flake.homeModules.clanker
        flake.homeModules.yubi
        flake.homeModules.sops
        flake.homeModules.input
        flake.homeModules.nixvim
        flake.homeModules.git
        flake.homeModules.lf
        flake.homeModules.zoxide
        flake.homeModules.secrets-ssh
      ]
      ++ [
        ../../modules
        ../../themes
      ];

    config = mkIf cfg.enable {
      vars = {
        root = mkDefault config.home.homeDirectory;
        flake.dir = mkDefault "${config.vars.root}/.dotfiles";
        cloud.dir = mkDefault "${config.vars.root}/nextcloud";
        repos.dir = mkDefault "${config.vars.root}/repos";
        pictures.dir = mkDefault "${config.vars.cloud.dir}/pictures";
        screenshots.dir = mkDefault "${config.vars.pictures.dir}/screenshots";
      };

      # docs:
      # https://nix-community.github.io/home-manager/index.xhtml#sec-install-nixos-module
      # https://nix-community.github.io/home-manager/options.xhtml#opt-home.activation
      # https://github.com/nix-community/home-manager/blob/master/modules/home-environment.nix
      # https://home-manager-options.extranix.com/

      home = {
        username = import ./name.nix;

        homeDirectory = mkForce "/home/${config.home.username}";

        preferXdgDirectories = mkDefault true;

        # This value determines the NixOS release from which the default
        # settings for stateful data, like file locations and database versions
        # on your system were taken. It‘s perfectly fine and recommended to leave
        # this value at the release version of the first install of this system.
        # Before changing this value read the documentation for this option
        # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
        stateVersion = "25.05"; # Did you read the comment?
      };

      private = {
        secrets.gh.hostsYml = mkDefault true;
      };

      modules = mkMerge [
        {
          sops.enable = mkDefault true;
          nixvim = {
            enable = mkDefault true;
            clanker = {
              enable = mkDefault true;
              claude.enable = mkDefault true;
            };
          };
          clanker = {
            enable = mkDefault true;
            claude.enable = mkDefault true;
            github-copilot.enable = mkDefault true;
          };
          bash.enable = mkDefault true;
          git.enable = mkDefault true;
          tmux.enable = mkDefault true;
          secrets.ssh.enable = mkDefault true;
          btop.enable = mkDefault true;
          deepseek.enable = mkDefault true;
          ws-claude.enable = mkDefault true;
          dev = {
            direnv.enable = mkDefault true;
            devenv.enable = mkDefault true;
          };
          gh.enable = mkDefault true;
          lf.enable = mkDefault true;
          yubi.enable = mkDefault true;
          tools.enable = mkDefault true;
          zoxide.enable = mkDefault true;
          ssh.enable = mkDefault true;
          starship.enable = mkDefault true;
          bluetooth.client = mkDefault "bluetui";
          pam.enable = mkDefault true;
          dconf.enable = mkDefault true;
          xdg.enable = mkDefault true;
        }

        # wsl-only modules
        (mkIf (cfg.uiEnv == "wsl") {
          fonts.enable = true;
          nixvim.wsl.enable = true;
          clanker.claude.pling.enable = true;
        })

        # gui-only modules
        (mkIf (cfg.uiEnv == "gui") {
          qt.enable = mkDefault true;
          gtk.enable = mkDefault true;
          proton.vpn.enable = mkDefault true;
          audio.enable = mkDefault true;
          terminal.emulator = mkDefault "kitty";
          browser.firefox = {
            firefox = {
              enable = mkDefault true;
            };
          };
          hyprland = {
            modules = {
              # todo: https://knowledgebase.frame.work/en_us/tablet-mode-and-screen-rotation-on-linux-SJkaIhBSbg
              # is this any better / even relevant?
              "rotate-screen".conf = let
                inherit (config.vars) monitors;
                inherit (config.utils.hyprLua) toLua;
                n = "center";
                v = monitors.devices.${n};
                monitor =
                  config.utils.fmtMonitor_lua
                  n
                  v
                  (monitors.arrangement.byName.${v.name} // {r = 2;});
              in
                #lua
                ''
                  hl.monitor(${toLua monitor})
                  hl.config(${toLua {
                    input = {
                      touchdevice.transform = 2;
                      tablet.transform = 2;
                      touchpad = {
                        flip_x = true;
                        flip_y = true;
                      };
                    };
                  }})
                '';

              # todo: maybe ein waybar toggle ding womit ich das dann togglen kann idk (📝)
              "scratchpad" = {
                # mutable config file / scratchpad
                conf = "";
                mutable = true;
              };
            };

            input.submaps = {
              "workspace" = {
                key = "W";
                binds = map (w: {
                  flags = "";
                  keys = ", ${toString w}";
                  dispatch = "hl.dsp.focus({ workspace = ${toString (if w == 0 then 10 else w)} })";
                  reset = true;
                }) (lists.range 0 9);
              };
              # todo: waybar indicator whether a submap is currently active
              "resize" = {
                key = "R";
                binds = [
                  {
                    flags = "e";
                    keys = ", right";
                    dispatch = "hl.dsp.window.resize({ x = 10, y = 0, relative = true })";
                  }
                  {
                    flags = "e";
                    keys = ", left";
                    dispatch = "hl.dsp.window.resize({ x = -10, y = 0, relative = true })";
                  }
                  {
                    flags = "e";
                    keys = ", up";
                    dispatch = "hl.dsp.window.resize({ x = 0, y = -10, relative = true })";
                  }
                  {
                    flags = "e";
                    keys = ", down";
                    dispatch = "hl.dsp.window.resize({ x = 0, y = 10, relative = true })";
                  }
                ];
              };
            };
          };
          gimp.enable = mkDefault true;
          discord.vesktop.enable = mkDefault true;
          discord.vesktop.theme = mkDefault "system24";
          libreoffice.enable = mkDefault true;
          nextcloud.enable = mkDefault true;
          cursor.enable = mkDefault true;
          fonts.enable = mkDefault true;
          obsidian.enable = mkDefault true;
          # rofi.enable = mkDefault true;
          # vscode.enable = mkDefault true;
          ytm.enable = mkDefault true;
          spotify.enable = mkDefault false;
          todoist = {
            enable = mkDefault true;
            cliProgram.enable = mkDefault true;
            # quickAdd = {
            #   enable = mkDefault true;
            #   impl = "rofi";
            # };
          };
          starship.enable = mkDefault true;
          zathura = {
            setDefault = mkDefault ["application/pdf"];
            enable = mkDefault true;
            systemClipboard.enable = mkDefault true;
          };
          tools = {
            qimgv.setDefault = mkDefault [
              "image/png"
              "video/webm"
              "image/jpeg"
              "image/gif"
              "image/bmp"
              "image/webp"
            ];
          };
        })

        # tui-only modules
        (mkIf (cfg.uiEnv == "tui") {
          #
        })

        (mkIf cfg.enableWorkSimple {
          ssh.enableWorkSimple = true;
          git.worksimple.enable = mkDefault true;
        })

        (mkIf (cfg.uiEnv == "gui" && cfg.enableWorkSimple) {
          browser = {
            chrome.chromium = {
              enable = mkDefault true;
              enableWorkSimple = mkDefault true;
            };
          };
          msteams.enable = true;
          postman.enable = true;
        })
      ];
    };
  }
