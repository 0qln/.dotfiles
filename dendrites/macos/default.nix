# What every Mac gets, besides what its host chooses.
{
  inputs,
  self,
  ...
}:
with inputs.nixpkgs.lib; {
  flake.darwinModules.macos = {
    config,
    pkgs,
    ...
  }: let
    user = config.system.primaryUser;
    loginShell = "/run/current-system/sw/bin/bash";
  in {
    # Nix's bash as the login shell: the shell Home Manager configures (prompt,
    # aliases, direnv, zoxide), not macOS' zsh. nix-darwin only sets shells of
    # users it fully manages (users.knownUsers), which an MDM-managed account
    # shouldn't be, so this sets just that one attribute, as chsh would.
    environment.shells = [pkgs.bashInteractive];
    system.activationScripts.postActivation.text = ''
      if [ "$(dscl . -read /Users/${user} UserShell 2>/dev/null | cut -d' ' -f2)" != ${loginShell} ]; then
        echo "setting ${user}'s login shell to ${loginShell}..."
        dscl . -create /Users/${user} UserShell ${loginShell}
      fi
    '';

    home-manager.sharedModules = [self.homeModules.macos];
  };

  # Home Manager's apps as Finder aliases, which Spotlight (and Launchpad)
  # find, unlike the symlink targets.darwin.linkApps makes. Rebuilt on every
  # switch: an alias points at one store path, the app's current one.
  flake.homeModules.macos = {
    config,
    lib,
    pkgs,
    ...
  }: let
    dir = "${config.home.homeDirectory}/Applications/Home Manager Apps";
    # the same as linkApps links
    apps = pkgs.buildEnv {
      name = "home-manager-applications";
      paths = config.home.packages;
      pathsToLink = ["/Applications"];
    };
  in {
    config = mkIf pkgs.stdenv.hostPlatform.isDarwin {
      targets.darwin.linkApps.enable = false;

      # Independent of linkApps: `apps` is built here. Only when switching from
      # linkApps does its old symlink sit at `dir`; linkGeneration removes it
      # as an orphan, and rm -rf would too (a symlink, not its target).
      home.activation.appAliases = lib.hm.dag.entryAfter ["linkGeneration"] (
        # bash
        ''
          run rm -rf ${escapeShellArg dir}
          run mkdir -p ${escapeShellArg dir}
          for app in ${apps}/Applications/*.app; do
            [ -e "$app" ] || continue
            run ${pkgs.mkalias}/bin/mkalias "$(${pkgs.coreutils}/bin/readlink -f "$app")" ${escapeShellArg dir}/"$(basename "$app")"
          done
        ''
      );
    };
  };
}
