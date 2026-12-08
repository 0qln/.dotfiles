{
  lib,
  config,
  inputs,
  pkgs,
  ...
}:
with lib; let
  flakeInputsToUpdate = lists.subtractLists ["private" "self"] (builtins.attrNames inputs);
  inputsStr = concatStringsSep " " flakeInputsToUpdate;
  flake = config.vars.flake.dir;
in {
  format = "󰅢  {}";
  interval = 300;
  exec = let
    updateScript = pkgs.writeShellScript "check-nix-updates" ''
      if [[ -d ${flake} ]]; then
        # Check on a copy: updating the real checkout and resetting it afterwards
        # wiped any edits made while the update ran.
        # (not using --output-lock-file, since then nix doesn't tell us what was updated)
        tmp=$(mktemp -d)
        cp ${flake}/flake.nix ${flake}/flake.lock "$tmp"/
        updates=$(nix flake update --flake "path:$tmp" \
          ${inputsStr} 2>&1 \
          | grep -c "Updated input"
        )
        rm -rf "$tmp"

        echo "$updates"
        exit 0
      fi

      echo "?"
    '';
  in "${updateScript}";
  exec-if = "test -d ${flake}";
  on-click = "${config.vars.terminal} sh -c 'cd ${flake} && nix flake update --commit-lock-file ${inputsStr} && echo \"Flake updated!\"; echo \"Press enter to exit\"; read'";
  # Same as `dots switch` in the devshell (stages new files, rebuilds this host).
  on-click-right = "${config.vars.terminal} sh -c '${flake}/bin/dots switch \"$(hostname)\"; echo \"Press enter to exit\"; read'";
  signal = 8;
  tooltip = true;
  tooltip-format = "{} Nix updates available\nLeft-click: Update flake\nRight-click: Rebuild system";
}
