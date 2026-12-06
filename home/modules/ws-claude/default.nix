{
  pkgs,
  config,
  lib,
  ...
}:
with lib; let
  cfg = config.modules.ws-claude;
  secret = "ws-claude/variables";
in {
  options.modules.ws-claude = {
    enable = mkEnableOption "claude-code wrapper that signs in with an OAuth token";
    secretFile = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = "The sops encrypted dotenv file that sets CLAUDE_CODE_OAUTH_TOKEN.";
    };
  };

  config = mkIf (cfg.enable && cfg.secretFile != null) {
    # Not in bash.secretFiles like the deepseek key: plain `claude` reads
    # CLAUDE_CODE_OAUTH_TOKEN too, so exporting it in every shell would move
    # every session onto this account. Only the wrapper loads it.
    sops.secrets.${secret} = {
      sopsFile = cfg.secretFile;
      format = "dotenv";
    };

    home.packages = [
      (pkgs.writeShellScriptBin "ws-claude" ''
        token_file="${config.sops.secrets.${secret}.path}"
        if [ ! -r "$token_file" ]; then
          echo "ws-claude: $token_file is not readable (sops secret not decrypted?)" >&2
          exit 1
        fi
        set -a; . "$token_file"; set +a

        # Both take precedence over CLAUDE_CODE_OAUTH_TOKEN, and a base URL
        # would send the token to some other endpoint.
        unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN ANTHROPIC_BASE_URL

        exec claude "$@"
      '')
    ];
  };
}
