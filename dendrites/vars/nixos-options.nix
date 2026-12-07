{lib, ...}:
with lib; {
  options.vars = {
    system = mkOption {
      type = types.str;
      description = "the system that is assumed in this flake";
    };

    home = mkOption {
      type = types.submodule {
        options = {
          config = mkOption {
            type = types.submodule {
              options = {
                backup = mkOption {
                  type = types.submodule {
                    options = {
                      extension = mkOption {
                        type = types.str;
                        description = "Backup file extension";
                      };
                      command = mkOption {
                        type = types.str;
                        description = "Backup file command";
                      };
                    };
                  };
                  default = {};
                  description = "Backup configuration";
                };
              };
            };
            default = {};
            description = "General configuration";
          };
        };
      };
      default = {};
      description = "Home directory configuration";
    };
  };
}
