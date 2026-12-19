{inputs, ...}:
with inputs.nixpkgs.lib; {
  flake.nixosModules.yubi = {config, ...}: let
    cfg = config.modules.yubi;
  in {
    options.modules.yubi = {
      enable = mkEnableOption "yubikey support";
    };

    config = mkIf cfg.enable {
      # smart-card daemon
      services.pcscd = {
        enable = true;
      };
    };
  };

  flake.homeModules.yubi = {
    pkgs,
    config,
    ...
  }: let
    cfg = config.modules.yubi;
  in {
    options.modules.yubi = {
      enable = mkEnableOption "yubikey tooling";
    };

    config = mkIf cfg.enable {
      home.packages = with pkgs; [
        yubikey-manager
        age-plugin-yubikey
      ];

      # Linux only: on macOS it would take SSH_AUTH_SOCK over from macOS' own
      # agent, which holds the host's key (and is what devbox forwards into
      # its VM), and it can't hold that key itself.
      services.yubikey-agent = {
        enable = pkgs.stdenv.hostPlatform.isLinux;
      };
    };
  };
}
