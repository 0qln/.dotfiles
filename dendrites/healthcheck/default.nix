# healthcheck: warnings about the state of the machine that no failing unit
# reports (failure-notify covers those). Checks that belong to one feature
# (e.g. "the last backup is old") live with that feature, not here. Every
# check reports through failure-notify's `notify`.
{
  inputs,
  self,
  ...
}:
with inputs.nixpkgs.lib; {
  flake.nixosModules.healthcheck = {
    config,
    pkgs,
    ...
  }: let
    cfg = config.modules.healthcheck;
    inherit (config.modules.failure-notify) notify;

    # smartd's own wrapper sets SMARTD_FULLMESSAGE before running this.
    smartdNotify = pkgs.writeShellScript "smartd-notify" ''
      printf '%s\n' "$SMARTD_FULLMESSAGE" \
        | ${getExe notify} "disk problem: $SMARTD_DEVICESTRING ($SMARTD_FAILTYPE)" high warning
    '';
  in {
    imports = [self.nixosModules.failure-notify];

    options.modules.healthcheck = {
      disk.enable = mkEnableOption ''
        SMART monitoring of every disk present when smartd starts, USB disks
        behind SAT bridges included. A disk plugged in later (a backup disk)
        isn't watched until smartd restarts
      '';
    };

    config = mkIf cfg.disk.enable {
      assertions = [
        {
          assertion = config.modules.failure-notify.enable;
          message = "modules.healthcheck reports through modules.failure-notify: enable it.";
        }
      ];

      services.smartd = {
        enable = true;
        # `notify` instead; nixpkgs' script only knows mail, wall and X11.
        notifications = {
          mail.enable = false;
          wall.enable = false;
          x11.enable = false;
        };
        # -a: health, attributes, error and self-test logs.
        # -o/-S on: offline data collection and attribute autosave.
        # -n standby,q: don't spin a sleeping disk up just to check it.
        # -s: short self-test daily at 02, long one on the 1st at 03 (hours on
        #     a 4 TB USB disk, so monthly).
        # -W: warn at 58 °C; 2.5" disks are rated to about 60.
        # -M exec: once per problem, through notify.
        defaults.monitored = concatStringsSep " " [
          "-a -o on -S on"
          "-n standby,q"
          "-s (S/../.././02|L/../01/./03)"
          "-W 0,0,58"
          "-m <nomailer> -M exec ${smartdNotify}"
        ];
        # DEVICESCAN takes the DEFAULT line; repeating it there only logs
        # "ignoring previous … Directive" for each option.
        defaults.autodetected = "";
      };
    };
  };
}
