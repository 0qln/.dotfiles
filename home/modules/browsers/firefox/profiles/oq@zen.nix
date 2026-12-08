args @ {pkgs, ...}: {
  isDefault = true;
  extensions.packages =
    [
      (import ../extensions/zen-internet.nix args)
      (import ../extensions/todoist.nix args)
    ]
    ++ (import ../extensions/_common.nix args);
  mods = [
    (import ../mods/transparent-zen.nix args)
    (import ../mods/better-unloaded-tabs.nix args)
    (import ../mods/lean.nix args)
    (import ../mods/pimp-your-pip.nix args)
  ];
  search = {
    engines = import ../search-engines pkgs;
    default = "ddg";
  };
}
