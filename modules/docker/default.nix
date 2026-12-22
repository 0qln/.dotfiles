{
  inputs,
  pkgs,
  config,
  lib,
  ...
}:
with lib; let
  cfg = config.modules.docker;
in {
  options.modules.docker = {
    enable = mkEnableOption "docker";
    serviceDataDir = mkOption {
      type = types.nullOr types.str;
      default = null;
    };
    rootless.enable = mkEnableOption "see `https://search.nixos.org/options?channel=25.11&show=virtualisation.docker.rootless.enable&type=options&query=virtualisation.docker`";
  };

  imports = [
    inputs.arion.nixosModules.arion
    inputs.self.nixosModules.backup
  ];

  config = mkIf cfg.enable {
    virtualisation.docker = {
      enable = true;
      daemon.settings = {
        data-root = mkIf (cfg.serviceDataDir != null) cfg.serviceDataDir;
        userland-proxy = false;
      };
      rootless = mkIf cfg.rootless.enable {
        enable = true;
        setSocketVariable = true;
      };
    };

    # nixpkgs orders containers after docker but doesn't bind them to it. So
    # `systemctl stop docker` kills them, their unit fails, Restart=on-failure
    # starts them again and that socket-activates docker right back. PartOf
    # stops them cleanly along with docker instead.
    systemd.services = mkMerge [
      (mkIf (config.virtualisation.oci-containers.backend == "docker") (
        mapAttrs' (_: c:
          nameValuePair c.serviceName {
            requires = ["docker.service"];
            partOf = ["docker.service"];
          })
        config.virtualisation.oci-containers.containers
      ))
      (mkIf (cfg.serviceDataDir != null) {
        docker.unitConfig.RequiresMountsFor = [cfg.serviceDataDir];
      })
    ];

    # Images, layers and containers come back from the registries; volumes
    # are data and stay in.
    modules.backup.exclude = mkIf (cfg.serviceDataDir != null) (map (d: "${cfg.serviceDataDir}/${d}") [
      "overlay2"
      "image"
      "containers"
      "containerd"
      "buildkit"
    ]);

    environment.systemPackages = with pkgs; [
      arion
    ];
  };
}
