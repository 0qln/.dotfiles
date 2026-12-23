{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.nixosModules.sessrumnir = {
    config,
    pkgs,
    ...
  }: let
    cfg = config.modules.sessrumnir;
    pkgs' = inputs.sessrumnir.packages.${pkgs.stdenv.hostPlatform.system};
    listen = "127.0.0.1:3000";
  in {
    options.modules.sessrumnir = {
      enable = mkEnableOption "Sessrúmnir, my personal site";

      fqdn = import ../../modules/acme/fqdn.nix {
        inherit config;
        lib = inputs.nixpkgs.lib;
      };
    };

    config = mkIf cfg.enable {
      # the message-in-a-bottle backend
      systemd.services.ratatoskr = {
        description = "Ratatoskr, Sessrúmnir's message-in-a-bottle backend";
        wantedBy = ["multi-user.target"];
        after = ["network.target"];
        environment.RATATOSKR_LISTEN = listen;
        serviceConfig = {
          ExecStart = getExe pkgs'.ratatoskr;
          DynamicUser = true;
          Restart = "on-failure";
        };
      };

      modules.acme.certs.${cfg.fqdn.acmeHost}.aliases = [cfg.fqdn.dn] ++ cfg.fqdn.aliases;

      services.nginx.virtualHosts.${cfg.fqdn.dn} = {
        serverAliases = cfg.fqdn.aliases;
        forceSSL = true;
        useACMEHost = cfg.fqdn.acmeHost;
        root = pkgs'.site;
        locations."/api/".proxyPass = "http://${listen}";
      };
    };
  };
}
