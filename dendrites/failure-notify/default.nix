{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.nixosModules.failure-notify = {
    config,
    pkgs,
    ...
  }: let
    cfg = config.modules.failure-notify;

    # A drop-in for every service on the host, so new services are covered
    # without opting in. The handler gets an empty drop-in of the same name,
    # which masks the global one: otherwise a failed notification would
    # notify about itself, forever. (see systemd.unit(5), "top-level drop-ins")
    dropIns = pkgs.runCommand "failure-notify-dropins" {} ''
      mkdir -p $out/lib/systemd/system/service.d $out/lib/systemd/system/notify-failure@.service.d
      cat > $out/lib/systemd/system/service.d/notify-failure.conf <<EOF
      [Unit]
      OnFailure=notify-failure@%N.service
      EOF
      touch $out/lib/systemd/system/notify-failure@.service.d/notify-failure.conf
    '';
  in {
    options.modules.failure-notify = {
      enable = mkEnableOption "push notifications when a service fails";

      ntfyUrlFile = mkOption {
        type = types.path;
        description = ''
          The sops encrypted ntfy topic URL, e.g. `https://ntfy.sh/<topic>`.
          On public ntfy.sh, anyone who knows the topic can read it, so keep
          the name long and random.
        '';
      };
    };

    # TODO: ntfy only for now. Maybe add email (msmtp) or a telegram bot as
    # another channel later.
    config = mkIf cfg.enable {
      sops.secrets."failure-notify/ntfyUrl" = {
        sopsFile = cfg.ntfyUrlFile;
        mode = "0400";
        format = "binary";
      };

      systemd.packages = [dropIns];

      systemd.services."notify-failure@" = {
        description = "Notify about the failure of %I";
        path = with pkgs; [curl systemd];
        scriptArgs = "%I";
        script = ''
          unit="$1.service"
          journalctl -u "$unit" -n 15 -o cat --no-pager \
            | curl -fsS --retry 3 \
                -H "Title: ${config.networking.hostName}: $unit failed" \
                -H "Priority: high" \
                -H "Tags: warning" \
                --data-binary @- \
                "$(cat ${config.sops.secrets."failure-notify/ntfyUrl".path})"
        '';
        serviceConfig.Type = "oneshot";
      };
    };
  };
}
