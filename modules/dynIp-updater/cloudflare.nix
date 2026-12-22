{
  lib,
  config,
  pkgs,
  ...
}:
with lib; let
  cfg = config.modules.dynIp-updater.cloudflare;
in {
  options.modules.dynIp-updater.cloudflare = {
    enable = mkEnableOption "cloudflare dynamic ip updater";
    records = mkOption {
      type = types.attrs;
      default = {};
      example = {
        root = ./root.env;
        wildcard = ./wildcard.env;
      };
    };
    staticRecords = mkOption {
      type = types.attrsOf types.str;
      default = {};
      example = {"vpn.example.com" = "10.100.0.1";};
      description = ''
        A records with a fixed address, by name. Unlike `records` they need no
        record id: each run looks the record up by name, creates it when it is
        missing and corrects it when its address differs.
      '';
    };
    staticRecordsCredentials = mkOption {
      type = types.str;
      default = "root";
      description = ''
        The entry in `records` whose secret supplies ZONE_ID and
        CLOUDFLARE_API_TOKEN for `staticRecords`. Its record id is not used.
      '';
    };
  };
  config = mkIf cfg.enable (let
    serviceName = "dynIp-updater.cloudflare";
    systemUser = "dynIp-updater-cloudflare";
    unitName = name:
      if name == "*"
      then serviceName
      else "${serviceName}-${name}";
    secretName = name: "${serviceName}/${unitName name}/config";
  in {
    environment.systemPackages = with pkgs; [
      curl
      bash
    ];

    users.groups.${systemUser} = {};
    users.users.${systemUser} = {
      group = systemUser;
      isSystemUser = true;
    };

    sops.secrets = let
      mkSecret = name: config:
        nameValuePair (secretName name) {
          sopsFile = config;
          owner = systemUser;
          group = systemUser;
          mode = "0400";
          format = "dotenv";
        };
    in
      attrsets.mapAttrs' mkSecret cfg.records;

    systemd.services = let
      staticName = "${serviceName}-static";

      # Name and address come from the config, not from a secret, so the
      # record is created on first run instead of having to exist beforehand.
      syncStatic = name: content: let
        body = builtins.toJSON {
          type = "A";
          inherit name content;
          ttl = 300;
          # a private address behind cloudflare's proxy would reach nothing
          proxied = false;
        };
      in ''
        existing=$(${getExe pkgs.curl} -fsS -G "$api" \
          --data-urlencode "type=A" --data-urlencode "name=${name}" \
          -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN")
        id=$(${getExe pkgs.jq} -r '.result[0].id // empty' <<< "$existing")
        current=$(${getExe pkgs.jq} -r '.result[0].content // empty' <<< "$existing")

        if [ -z "$id" ]; then
          echo "${name}: creating A ${content}"
          ${getExe pkgs.curl} -fsS -X POST "$api" "''${auth[@]}" -d ${escapeShellArg body} >/dev/null
        elif [ "$current" != "${content}" ]; then
          echo "${name}: $current -> ${content}"
          ${getExe pkgs.curl} -fsS -X PUT "$api/$id" "''${auth[@]}" -d ${escapeShellArg body} >/dev/null
        else
          echo "${name}: up to date (${content})"
        fi
      '';

      static = optionalAttrs (cfg.staticRecords != {}) {
        ${staticName} = {
          description = "Keep fixed cloudflare A records in place.";
          after = ["network-online.target"];
          wants = ["network-online.target"];
          # runs on activation, so a changed record lands with the switch
          wantedBy = ["multi-user.target"];
          serviceConfig = {
            Type = "oneshot";
            User = systemUser;
            Group = systemUser;
            ExecStart = pkgs.writeShellScript staticName ''
              set -euo pipefail

              source "${config.sops.secrets.${secretName cfg.staticRecordsCredentials}.path}"

              api="https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records"
              auth=(-H 'Content-Type: application/json' -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN")

              ${concatStrings (mapAttrsToList syncStatic cfg.staticRecords)}
            '';
            Restart = "on-failure";
            RestartSec = "30s";
            LockPersonality = true;
            PrivateTmp = true;
            ProtectSystem = "strict";
          };
        };
      };

      mkUpdater = name: _config:
        nameValuePair (unitName name) {
          after = ["network.target"];
          wants = ["network-online.target"];
          description = "Send dynamic ip address changes to cloudflare.";
          serviceConfig = {
            User = systemUser;
            Group = systemUser;
            ExecStart = pkgs.writeShellScript serviceName ''
              set -euo pipefail

              source "${config.sops.secrets.${secretName name}.path}"

              # Name resolution fails for a few seconds while the line
              # reconnects, which is exactly when the IP changes. Retrying
              # here instead of Restart= keeps OnFailure from notifying.
              retry=(--retry 5 --retry-all-errors --retry-delay 5)

              IP=$(${getExe pkgs.curl} "''${retry[@]}" ipinfo.io/ip)
              echo "ip: $IP"

              ${getExe pkgs.curl} "''${retry[@]}" https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records/$DNS_RECORD_ID \
                -X PUT \
                -H 'Content-Type: application/json' \
                -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
                -d "${strings.escape ["\""] (builtins.toJSON {
                name = "$DNS_RECORD_NAME";
                type = "$DNS_RECORD_TYPE";
                content = "$IP";
                ttl = 300;
              })}"
            '';
            Restart = "on-failure";
            RestartSec = "30s";
            LockPersonality = true;
            PrivateTmp = true;
            ProtectSystem = "strict";
          };
        };
    in
      attrsets.mapAttrs' mkUpdater cfg.records // static;

    systemd.timers = let
      mkTimer = name: _config: (nameValuePair (unitName name) {
        wantedBy = ["timers.target"];
        timerConfig = {
          OnBootSec = "10min";
          OnUnitActiveSec = "10min";
        };
      });

      # puts back a record that was edited or deleted by hand
      static = optionalAttrs (cfg.staticRecords != {}) {
        "${serviceName}-static" = {
          wantedBy = ["timers.target"];
          timerConfig = {
            OnBootSec = "10min";
            OnUnitActiveSec = "1d";
          };
        };
      };
    in
      attrsets.mapAttrs' mkTimer cfg.records // static;
  });
}
