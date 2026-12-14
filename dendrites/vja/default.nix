{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.homeModules.vja = {
    config,
    pkgs,
    ...
  }: let
    cfg = config.modules.vja;
    url = "https://vikunja.${config.vars.hosts.lifbrasir.fqdns.primary.dn}";
  in {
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
