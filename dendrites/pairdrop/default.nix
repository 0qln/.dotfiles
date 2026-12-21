{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.nixosModules.pairdrop = {
    config,
    pkgs,
    ...
  }: let
    cfg = config.modules.pairdrop;
    turnPort = 3478;
    # The router forwards this range (UDP) and turnPort (TCP and UDP) to this
    # machine. The Fritzbox allows at most 256 ports per forwarded range.
    relayPorts = {
      from = 49152;
      to = 49407;
    };
    rtcConfig = "/run/pairdrop/rtc-config.json";
    publicIp = "${getExe pkgs.curl} -fsS --retry 5 --retry-all-errors --retry-delay 5 https://ipinfo.io/ip";
  in {
    options.modules.pairdrop = {
      enable = mkEnableOption "PairDrop, with a coturn server for transfers between networks";

      port = mkOption {
        type = types.port;
        default = 3020;
        description = "Port PairDrop listens on, behind nginx.";
      };

      basicAuthFile = mkOption {
        type = types.path;
        description = ''
          The sops encrypted htpasswd file. PairDrop has no access control of
          its own: without this, anyone can open rooms and pair devices here.
        '';
      };

      turnSecretFile = mkOption {
        type = types.path;
        description = ''
          The sops encrypted coturn static-auth-secret, a single line, e.g.
          `openssl rand -hex 32`. PairDrop derives its TURN credential from it.
        '';
      };

      fqdn = {
        dn = mkOption {
          type = types.str;
          description = "The primary FQDN, also the TURN server's name.";
        };

        acmeHost = mkOption {
          type = types.str;
          description = "The host domain that has an SSL certificate.";
        };
      };
    };

    config = mkIf cfg.enable {
      modules.acme.certs.${cfg.fqdn.acmeHost}.aliases = [cfg.fqdn.dn];

      sops.secrets = {
        "pairdrop/basicAuth" = {
          sopsFile = cfg.basicAuthFile;
          owner = config.services.nginx.user;
          mode = "0400";
          format = "binary";
        };
        # coturn reads it as turnserver; PairDrop runs as a DynamicUser and
        # gets it through LoadCredential.
        "pairdrop/turnSecret" = {
          sopsFile = cfg.turnSecretFile;
          owner = "turnserver";
          mode = "0400";
          format = "binary";
        };
      };

      services = {
        pairdrop = {
          enable = true;
          inherit (cfg) port;
          environment = {
            RTC_CONFIG = rtcConfig;
            # one proxy hop: nginx
            RATE_LIMIT = 1;
          };
        };

        coturn = {
          enable = true;
          realm = cfg.fqdn.dn;
          listening-port = turnPort;
          min-port = relayPorts.from;
          max-port = relayPorts.to;
          use-auth-secret = true;
          static-auth-secret-file = config.sops.secrets."pairdrop/turnSecret".path;
          # WebRTC encrypts end to end; TLS would only help on networks that
          # block everything but 443.
          no-tls = true;
          no-dtls = true;
          no-tcp-relay = true;
          no-cli = true;
          # Keep the relay from reaching into the home network or this host.
          extraConfig = ''
            no-multicast-peers
            denied-peer-ip=0.0.0.0-0.255.255.255
            denied-peer-ip=10.0.0.0-10.255.255.255
            denied-peer-ip=100.64.0.0-100.127.255.255
            denied-peer-ip=127.0.0.0-127.255.255.255
            denied-peer-ip=169.254.0.0-169.254.255.255
            denied-peer-ip=172.16.0.0-172.31.255.255
            denied-peer-ip=192.168.0.0-192.168.255.255
            denied-peer-ip=::1
            denied-peer-ip=fc00::-fdff:ffff:ffff:ffff:ffff:ffff:ffff:ffff
            denied-peer-ip=fe80::-febf:ffff:ffff:ffff:ffff:ffff:ffff:ffff
          '';
        };

        nginx.virtualHosts.${cfg.fqdn.dn} = {
          forceSSL = true;
          useACMEHost = cfg.fqdn.acmeHost;
          basicAuthFile = config.sops.secrets."pairdrop/basicAuth".path;
          locations."/" = {
            proxyPass = "http://127.0.0.1:${toString cfg.port}";
            proxyWebsockets = true;
            # PairDrop groups peers by this address; $remote_addr, not the
            # client's own header, so it can't be spoofed.
            extraConfig = ''
              proxy_set_header X-Forwarded-For $remote_addr;
            '';
          };
        };
      };

      systemd.services = {
        # A long-lived TURN REST credential, handed to every client that gets
        # past basic auth. It expires at the largest timestamp coturn accepts
        # (2^31 - 1, January 2038): it rejects 4102444800 (2100) as unknown.
        pairdrop.serviceConfig = {
          LoadCredential = ["turn-secret:${config.sops.secrets."pairdrop/turnSecret".path}"];
          RuntimeDirectory = "pairdrop";
          ExecStartPre = pkgs.writeShellScript "pairdrop-rtc-config" ''
            set -euo pipefail
            user=2147483647:pairdrop
            secret=$(< "$CREDENTIALS_DIRECTORY/turn-secret")
            pass=$(printf %s "$user" | ${getExe pkgs.openssl} dgst -sha1 -hmac "$secret" -binary | ${pkgs.coreutils}/bin/base64)
            ${getExe pkgs.jq} -n --arg u "$user" --arg p "$pass" '{
              sdpSemantics: "unified-plan",
              iceServers: [
                {urls: "stun:${cfg.fqdn.dn}:${toString turnPort}"},
                {urls: "turn:${cfg.fqdn.dn}:${toString turnPort}", username: $u, credential: $p}
              ]
            }' > ${rtcConfig}
          '';
        };

        # Behind NAT, coturn has to announce the public address, which is
        # dynamic: read it on start, and restart when it changes.
        coturn.preStart = mkAfter ''
          lan=$(${pkgs.iproute2}/bin/ip -4 route get 1.1.1.1 | ${getExe pkgs.gnused} -n 's/.* src \([0-9.]*\).*/\1/p')
          public=$(${publicIp})
          printf 'relay-ip=%s\nexternal-ip=%s/%s\n' "$lan" "$public" "$lan" >> /run/coturn/turnserver.cfg
        '';

        coturn-public-ip = {
          description = "Restart coturn when the public IP changes.";
          after = ["coturn.service"];
          serviceConfig.Type = "oneshot";
          script = ''
            want=$(${publicIp})
            [[ $want =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "bad answer: $want"; exit 1; }
            have=$(${getExe pkgs.gnused} -n 's|^external-ip=\([^/]*\)/.*|\1|p' /run/coturn/turnserver.cfg)
            if [ "$want" != "$have" ]; then
              echo "public ip $have -> $want, restarting coturn"
              systemctl restart coturn.service
            fi
          '';
        };
      };

      systemd.timers.coturn-public-ip = {
        wantedBy = ["timers.target"];
        timerConfig = {
          OnBootSec = "10min";
          OnUnitActiveSec = "10min";
        };
      };

      networking.firewall = {
        allowedTCPPorts = [turnPort];
        allowedUDPPorts = [turnPort];
        allowedUDPPortRanges = [relayPorts];
      };
    };
  };
}
