{
  config,
  osConfig,
  lib,
  ...
}:
with lib; let
  cfg = config.modules.ssh;
  lifbrasirVpn = osConfig.vars.hosts.lifbrasir.vpnFqdn;
in {
  options.modules.ssh = {
    enable = mkEnableOption "ssh config";
    enableWorkSimple = mkEnableOption "work simple stuff";
  };

  config = mkIf cfg.enable {
    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
      settings = mkMerge [
        {
          "*" = {
            forwardAgent = false;
            addKeysToAgent = "no";
            compression = false;
            serverAliveInterval = 0;
            serverAliveCountMax = 3;
            hashKnownHosts = false;
            userKnownHostsFile = "~/.ssh/known_hosts";
            controlMaster = "no";
            controlPath = "~/.ssh/master-%r@%n:%p";
            controlPersist = "no";
          };
        }
        (let
          lifbrasirCfg = mkIf (builtins.hasAttr "server" config.modules.secrets.ssh.identities) {
            user = "root";
            identityFile = config.modules.secrets.ssh.identities.server;
            identitiesOnly = true;
            forwardAgent = true;
            addKeysToAgent = "yes";
          };
        in {
          # The name that resolves to the VPN address: `dots-lifbrasir` and
          # `ssh root@$lifbrasir` connect to it. lifbrasir's public names get no
          # entry, since public port 22 is gitea's SSH server.
          ${lifbrasirVpn} = lifbrasirCfg;
        })
        (mkIf cfg.enableWorkSimple
          (let
            defaultCfg = {
              identityFile = config.modules.secrets.ssh.identities.work;
              user = "root";
              forwardAgent = true;
            };
          in {
            "kimai.unicorns.software" = defaultCfg;
            "nginx.unicorns.software" = defaultCfg;
            "odoo-dev.worksimple.de" = defaultCfg;
          }))
      ];
    };
  };
}
