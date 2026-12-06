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
          "0qln.duckdns.org" = lifbrasirCfg;
          "07112025.xyz" = lifbrasirCfg;
          # The name that resolves to the VPN address: `dots-lifbrasir` and
          # `ssh root@$lifbrasir` connect to it.
          ${lifbrasirVpn} = lifbrasirCfg;
        })
        {
          # gitea SSH is only reachable over the VPN (lifbrasir scopes port 22
          # to its WireGuard interface), so send the public hostname to the
          # VPN name for SSH only. HTTPS/web still uses the public IP.
          # Meant to go once gitea gets its own public SSH port (TODO.md).
          "git.07112025.xyz" = {
            hostname = lifbrasirVpn;
            user = "gitea";
            # Same sshd either way: check it against the known_hosts entry for
            # the public name instead of prompting for the VPN name.
            hostKeyAlias = "git.07112025.xyz";
          };
        }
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
