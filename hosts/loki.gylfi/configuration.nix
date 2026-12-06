let
  theme = "windows-terminal-1";
in
  {
    config,
    flake,
    inputs,
    lib,
    ...
  }:
    with lib; {
      imports = [
        inputs.private.nixosModules."loki.gylfi"

        flake.nixosModules.odoo
        flake.nixosModules.kimai
        flake.nixosModules.checkmk
        flake.nixosModules.agent-jail

        ./wslconfig.nix
        ./wireguard-windows.nix
      ];

      modules = {
        odoo.enable = true;
        kimai.enable = true;
        checkmk.enable = true;
        agent-jail.enable = true;
        docker = {
          enable = true;
          rootless.enable = true;
        };
      };

      home-manager = {
        users.oq = _: {
          imports = [
            flake.homeModules.odoo
            flake.homeModules.kimai
            flake.homeModules.checkmk
            flake.homeModules.agent-jail
            flake.homeModules."themes/${theme}"
          ];

          themes.${theme}.enable = true;

          settings = {
            enable = true;
            enableWorkSimple = true;
          };

          modules = {
            odoo.enable = true;
            kimai.enable = true;
            checkmk.enable = true;
            agent-jail.enable = true;
          };

          private = {
            secrets.ssh = {
              server = true;
              work = true;
              work-devops = true;
            };
          };
        };
      };
    }
