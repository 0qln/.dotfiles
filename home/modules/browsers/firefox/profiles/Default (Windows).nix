# we can even extend imperatively created profiles :D
args @ {pkgs, ...}: {
  isDefault = true;
  path = "89h16xs5.Default (alpha)";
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
