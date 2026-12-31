# dev: settings for software development.
{...}: {
  flake.nixosModules.dev = {
    config,
    lib,
    ...
  }:
    with lib; let
      cfg = config.modules.dev;
    in {
      options.modules.dev = {
        profiling.enable = mkEnableOption ''
          CPU profiling of your own processes with perf (cargo flamegraph)
          without root
        '';
      };

      config = mkIf cfg.profiling.enable {
        # The kernel defaults to 2, where perf can't open the hardware
        # cycle counter for user processes. 1 allows that but still keeps
        # kernel profiling and raw tracepoints locked.
        boot.kernel.sysctl."kernel.perf_event_paranoid" = 1;
      };
    };
}
