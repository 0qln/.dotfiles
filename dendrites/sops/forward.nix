# Another machine's decrypted secrets, shared in, instead of decrypting here.
# For the devbox VM: the YubiKey stays on the Mac, so the Mac decrypts and
# Lima shares its sops-nix secrets dir into the VM (see dendrites/devbox).
#
# Every secret keeps the path it would have here: the default dir links to
# the shared one, and secrets placed elsewhere (ssh keys, gh's hosts.yml, …)
# link to their file in it. Both machines declare the same secrets, so the
# names match.
{
  config,
  lib,
  ...
}:
with lib; let
  cfg = config.modules.sops;
  dir = cfg.forwardFrom;
  inherit (config.sops) defaultSymlinkPath secrets;
  placed = filterAttrs (name: s: s.path != "${defaultSymlinkPath}/${name}") secrets;
in {
  options.modules.sops.forwardFrom = mkOption {
    type = types.nullOr types.str;
    default = null;
    example = "/mnt/mac-secrets";
    description = ''
      A directory holding another machine's decrypted secrets, by name. Set,
      nothing is decrypted here and every secret links into it.
    '';
  };

  config = mkIf (cfg.enable && dir != null) {
    assertions = [
      {
        assertion = !cfg.yubikey.enable;
        message = "modules.sops: forwardFrom and yubikey.enable exclude each other.";
      }
    ];

    # nothing to decrypt here
    systemd.user.services.sops-nix.Install.WantedBy = mkForce [];

    # todo(devbox): the shared files belong to the Mac's user (uid 501) with
    # mode 0400/0600; check oq (uid 1000) in the VM can read them through
    # virtiofs, else they need copying with readable modes on the Mac side.
    home.activation.sops-nix = mkForce (hm.dag.entryAfter ["writeBoundary"] (
      # bash
      ''
        run mkdir -p ${escapeShellArg (dirOf defaultSymlinkPath)}
        run ln -sfn ${escapeShellArg dir} ${escapeShellArg defaultSymlinkPath}
      ''
      + concatMapStrings (name: let
        path = placed.${name}.path;
      in
        # bash
        ''
          run mkdir -p "$(dirname ${escapeShellArg path})"
          run ln -sfn ${escapeShellArg "${dir}/${name}"} ${escapeShellArg path}
        '') (attrNames placed)
    ));
  };
}
