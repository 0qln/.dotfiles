{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.vja = {
    config,
    pkgs,
    ...
  }: let
    cfg = config.modules.vja;
    url = "https://vikunja.${config.vars.hosts.lifbrasir.fqdns.primary.dn}";

    # The API token may not read /user, which is where vja looks up the
    # default project. So the project is always passed explicitly.
    add = "${getExe pkgs.vja} add --project ${escapeShellArg cfg.quickAdd.project}";
  in {
    options.modules.vja = {
      enable = mkEnableOption "vja, the Vikunja cli";

      tokenFile = mkOption {
        type = types.path;
        description = ''
          The sops encrypted `{"token": "tk_…"}`, a Vikunja API token
          (settings → API tokens) that may read projects, labels and tasks
          and create tasks. vja has no option for API tokens, but sends what
          it finds in token.json as a bearer token all the same.
        '';
      };

      quickAdd = {
        enable = mkEnableOption "a popup that adds a task";

        impl = mkOption {
          type = types.enum ["terminal" "rofi"];
          default = "terminal";
          description = "The implementation of the popup.";
        };

        project = mkOption {
          type = types.str;
          default = "Inbox";
          description = "The project new tasks go into (id or title).";
        };

        rofi.configFile = mkOption {
          type = types.path;
          default = ./quick-add.rasi;
          description = ''
            The look of the rofi popup; themes set this. The command that adds
            the task is added on top, so it does not belong in here.
          '';
        };

        exec = mkOption {
          type = types.str;
          readOnly = true;
          description = "The command that opens the popup, for a keybind.";
          default =
            {
              terminal = "[float; center; size 600 100] ${config.vars.terminal} --class vja-quick-add -e ${getExe (pkgs.writeShellScriptBin "vja-quick-add" ''
                read -rp "Add a new task: " task
                ${add} "$task"
              '')}";

              # can't use dmenu: it outputs the selection, which loses the
              # whole task the user typed.
              rofi = "rofi -show run -config ${pkgs.writeText "vja-quick-add.rasi" ''
                @import "${cfg.quickAdd.rofi.configFile}"

                configuration {
                    modes: [run];
                    run-command: "${add} '{cmd}'";
                }
              ''}";
            }
            .${
              cfg.quickAdd.impl
            };
        };
      };
    };

    config = mkIf cfg.enable {
      home.packages = [pkgs.vja] ++ optional (cfg.quickAdd.enable && cfg.quickAdd.impl == "rofi") pkgs.rofi;

      xdg.configFile."vja/config.rc".text = ''
        [application]
        frontend_url=${url}
        api_url=${url}/api/v2
      '';

      sops.secrets."vja/token" = {
        sopsFile = cfg.tokenFile;
        format = "json";
        key = "";
        path = "${config.xdg.configHome}/vja/token.json";
      };
    };
  };
}
