# The `fqdn` options of a service behind nginx, declared the same way in every
# service module:
#
#   options.modules.<service>.fqdn = import ../acme/fqdn.nix {inherit lib config;};
#
# The service still writes its own nginx virtual host (they differ too much to
# generate) and adds `dn` to its certificate's aliases.
{
  lib,
  config,
}:
with lib; {
  dn = mkOption {
    type = types.str;
    description = "The service's FQDN.";
  };

  aliases = mkOption {
    type = types.listOf types.str;
    default = [];
    description = "Further names for the service, on the same certificate.";
  };

  acmeHost = mkOption {
    type = types.str;
    default = config.modules.acme.defaultHost;
    defaultText = literalExpression "config.modules.acme.defaultHost";
    description = "The `modules.acme.certs` entry whose certificate covers `dn`.";
  };
}
