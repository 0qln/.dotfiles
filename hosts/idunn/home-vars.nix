{...}: {
  # A worksimple company device.
  settings.enableWorkSimple = true;

  private.secrets.ssh = {
    server = true;
    work = true;
    work-devops = true;
  };

  vars = {
    # macOS gives the first user uid 501.
    user.uid = 501;

    monitors = {
      devices = {
        center = {
          name = "<builtin>";
          dim = {
            s = 1.0;
            h = 1080;
            w = 1920;
          };
          workspaces = [1 2 3 4 5 6 7 8 9];
        };
      };

      arrangement = {
        byPictogram = "-";
      };
    };
  };
}
