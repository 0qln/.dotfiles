{
  description = "My dotfiles";

  inputs = {
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";

    nixpkgs.url = "nixpkgs/nixos-unstable";

    nixpkgs-server.url = "nixpkgs/nixos-unstable";

    nixpkgs-stable.url = "nixpkgs/nixos-25.05";

    nixpkgs-hot.url = "nixpkgs/nixos-unstable";

    # Dedicated, independently-pinned nixpkgs used only for freyja's kernel.
    # Its nixos-unstable kernel (6.18.34+) carries the upstream btmtk fix
    # e3ac0d9f1a20 ("accept too short WMT FUNC_CTRL events") that the kernel
    # in `nixpkgs` (6.18.32) lacks, fixing MT7925 Bluetooth init. Pulled
    # prebuilt from cache.nixos.org, so no local kernel compilation.
    # Kept separate from `nixpkgs-hot` to avoid rebuilding hot packages on
    # other hosts. see: https://bugzilla.kernel.org/show_bug.cgi?id=221521
    nixpkgs-freyja-kernel.url = "nixpkgs/nixos-unstable";

    # Dedicated, independently-pinned nixpkgs used only for nextcloud's PHP.
    # `nixpkgs` (nixos-unstable) still ships PHP 8.4.26, which is vulnerable to
    # the PHP2Shell RCEs (CVE-2026-109618 / CVE-2026-109619, CVSS 9.2, exploited
    # in the wild since before disclosure). The fixed 8.4.27 reached
    # nixos-unstable-small first. Kept separate so the rest of the system stays
    # on the usual pin. Drop this input once `nixpkgs` carries >= 8.4.27.
    # see: https://github.com/NixOS/nixpkgs/pull/576853
    nixpkgs-php.url = "nixpkgs/nixos-unstable-small";

    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flake-parts.url = "github:hercules-ci/flake-parts";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    private = {
      # gitea's own SSH server: the Fritzbox maps public port 22 onto it, while
      # port 22 on lifbrasir itself is the VPN/LAN-only sshd
      url = "git+ssh://gitea@git.07112025.xyz/0qln/.private.git";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
        sops-nix.follows = "sops-nix";
      };
    };

    # WorkSimple agent skills. `git+ssh` rather than `github:` because the
    # repo is private: the `github:` fetcher goes through the GitHub API and
    # 404s without an `access-tokens` entry in nix.conf, while git+ssh uses
    # git and an ssh key GitHub knows (on a new machine, the YubiKey's; see
    # dots-bootstrap). Input-free upstream, so there is nothing to `follows`.
    ws-skills = {
      url = "git+ssh://git@github.com/WorkSimple-GmbH/skills";
    };

    ponytail = {
      url = "github:DietrichGebert/ponytail";
      flake = false;
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hyprland = {
      url = "github:hyprwm/hyprland";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    waybar = {
      url = "github:Alexays/Waybar";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hyprpaper = {
      url = "github:hyprwm/hyprpaper";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    bongocat = {
      url = "github:0qln/wayland-bongocat";
    };
    cartograph-cf = {
      url = "github:0qln/Cartograph";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    angel-wish = {
      url = "github:0qln/angel-wish";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    ruritania = {
      url = "github:0qln/Ruritania";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    kingjola = {
      url = "github:0qln/Kingjola";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    old-london = {
      url = "github:0qln/old-london";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sigokae = {
      url = "github:0qln/sigokae";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    citadel-of-blackrose = {
      url = "github:0qln/citadel-of-blackrose";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL/main";
    };
    # macOS system config for idunn, and Homebrew (for casks) installed by it.
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-homebrew = {
      url = "github:zhaofengli/nix-homebrew";
    };
    # NixOS as a Lima guest, for the devbox VM on macOS. Only its module is
    # used, so its own nixpkgs (for building images) follows ours.
    nixos-lima = {
      url = "github:nixos-lima/nixos-lima";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nixpkgs-unstable.follows = "nixpkgs";
    };
    nixvim = {
      url = "github:nix-community/nixvim";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    arion = {
      url = "github:hercules-ci/arion";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sparkyfitness = {
      url = "github:CodeWithCJ/SparkyFitness";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # my personal site
    sessrumnir = {
      url = "github:0qln/sessrumnir";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
      };
    };

    mxw = {
      url = "github:dxbednarczyk/mxw";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nephrid = {
      url = "git+https://github.com/0qln/Nephrid.git?lfs=1";
    };
  };

  outputs = inputs @ {
    self,
    nur,
    flake-parts,
    home-manager,
    ...
  }:
    flake-parts.lib.mkFlake {inherit inputs;} ({withSystem, ...}: let
      inherit (inputs.nixpkgs) lib;

      # Evaluates a single dendrite module outside flake-parts, so the flake can use
      # it (utils, vars) while building its outputs. Only works while that dendrite
      # needs nothing but `inputs`. If one starts needing flake-parts args (config,
      # self, withSystem), read it from self.nixosModules instead of using the heavy
      # mkFlake.
      evalDendrite = {
        path,
        attrPath,
        specialArgs ? {},
      }: let
        dendrite = import path {inherit inputs;};
        module = lib.attrByPath attrPath {} dendrite;
      in
        lib.evalModules {
          modules = [module];
          inherit specialArgs;
        };

      utilz =
        (evalDendrite {
          path = ./dendrites/utils;
          attrPath = ["flake" "nixosModules" "utils"];
        }).config.utils;

      vars = pkgs:
        (evalDendrite {
          path = ./dendrites/vars;
          attrPath = ["flake" "nixosModules" "vars"];
          specialArgs = {inherit pkgs;};
        }).config.vars;

      hosts = utilz.mods.collectMods ./hosts;

      profiles = (utilz.mods.collectMods ./profiles) ++ [""];

      hm = {
        users = utilz.mods.collectMods ./home/users;
        themes = utilz.mods.collectMods ./dendrites/themes;
        envs = user: (import ./home/users/${user}/envs.nix);
      };

      pkgss = system: {
        pkgs = import inputs.nixpkgs {inherit system;};
        pkgs-server = import inputs.nixpkgs-server {inherit system;};
        pkgs-stable = import inputs.nixpkgs-stable {inherit system;};
        pkgs-hot = import inputs.nixpkgs-hot {inherit system;};
      };

      mkHostArgs = host: system: let
        inherit (pkgss system) pkgs-stable pkgs-server pkgs-hot;
      in {
        inherit utilz;
        inherit inputs;
        inherit pkgs-stable;
        inherit pkgs-server;
        inherit pkgs-hot;
        flake = self;
        host-name = utilz.sanitizeHostName host;
      };

      nixosOptsModules = lib.attrValues (
        lib.filterAttrs (n: _: lib.hasSuffix "-opts" n) self.nixosModules
      );

      homeOptsModules = lib.attrValues (
        lib.filterAttrs (n: _: lib.hasSuffix "-opts" n) self.homeModules
      );

      mkNixosSystem = host: system: extraModules:
        withSystem system (_:
          inputs.nixpkgs.lib.nixosSystem {
            specialArgs = mkHostArgs host system;
            modules =
              extraModules
              ++ nixosOptsModules
              ++ [
                {
                  home-manager.sharedModules = homeOptsModules;
                }
              ];
          });
    in {
      options = {
        flake.homeModules = lib.mkOption {
          type = lib.types.lazyAttrsOf lib.types.unspecified;
          default = {};
          # The key makes repeated imports of the same module (e.g. from a user
          # and from a theme that depends on it) count as one.
          apply = lib.mapAttrs (name: module: {
            key = "dotfiles#homeModules.${name}";
            _file = "${toString ./flake.nix}#homeModules.${name}";
            imports = [module];
          });
          description = "Home Manager modules exported by the flake.";
        };

        # Replaces flake-parts' own declaration (disabled below), which wraps the
        # modules without a key, so repeated imports wouldn't dedupe.
        flake.nixosModules = lib.mkOption {
          type = lib.types.lazyAttrsOf lib.types.deferredModule;
          default = {};
          apply = lib.mapAttrs (name: module: {
            _class = "nixos";
            key = "dotfiles#nixosModules.${name}";
            _file = "${toString ./flake.nix}#nixosModules.${name}";
            imports = [module];
          });
          description = "NixOS modules exported by the flake.";
        };

        # nix-darwin modules, keyed like the NixOS ones.
        flake.darwinModules = lib.mkOption {
          type = lib.types.lazyAttrsOf lib.types.deferredModule;
          default = {};
          apply = lib.mapAttrs (name: module: {
            _class = "darwin";
            key = "dotfiles#darwinModules.${name}";
            _file = "${toString ./flake.nix}#darwinModules.${name}";
            imports = [module];
          });
          description = "nix-darwin modules exported by the flake.";
        };
      };

      disabledModules = ["${inputs.flake-parts}/modules/nixosModules.nix"];

      imports = let
        isDirectory = f: t: t == "directory";

        hasDefaultNix = dir: f: t: (
          builtins.readDir ./${dir}/${f}
          |> builtins.hasAttr "default.nix"
        );

        hasOptsNix = dir: f: t: (
          builtins.readDir ./${dir}/${f}
          |> builtins.hasAttr "opts.nix"
        );

        collectDendrites = dir:
          builtins.readDir ./${dir}
          |> inputs.nixpkgs.lib.attrsets.filterAttrs isDirectory
          |> inputs.nixpkgs.lib.attrsets.filterAttrs (hasDefaultNix dir)
          |> builtins.attrNames
          |> builtins.map (x: ./${dir}/${x});

        collectOptsNix = dir:
          builtins.readDir ./${dir}
          |> inputs.nixpkgs.lib.attrsets.filterAttrs isDirectory
          |> inputs.nixpkgs.lib.attrsets.filterAttrs (hasOptsNix dir)
          |> builtins.attrNames
          |> builtins.map (x: ./${dir}/${x}/opts.nix);
      in
        [hosts/${"lif?dendrite"}/default.nix]
        ++ (collectDendrites "dendrites")
        ++ (collectDendrites "dendrites/themes")
        ++ (collectOptsNix "dendrites")
        ++ (collectOptsNix "dendrites/themes");

      config = {
        _module.args = {inherit mkHostArgs mkNixosSystem;};

        systems = ["x86_64-linux" "aarch64-linux" "aarch64-darwin"];

        perSystem = {pkgs, ...}: {
          devShells.default = with pkgs; let
            lifbrasir = (vars pkgs).hosts.lifbrasir.vpnFqdn;

            var-ensure = key: val:
            # bash
            ''[ -z "''$${key}" ] && export ${key}="${val}"'';
          in
            pkgs.mkShell {
              name = "dotfiles";
              packages = [
                git
                alejandra
                fd
                sops
                age-plugin-yubikey
                # ssh with FIDO2 support, for the YubiKeys' ssh keys (yubi-*),
                # which macOS' own ssh may lack
                openssh
              ];

              shellHook =
                # bash
                ''
                  ${var-ensure "lifbrasir" lifbrasir}
                  export PATH="$PWD/bin:$PATH"
                '';
            };
        };

        flake = let
          getSystem = host: let
            fallback = (vars {}).system;
            systemPath = ./hosts/${host}/system.nix;
          in
            if builtins.pathExists systemPath
            then (import systemPath)
            else fallback;

          # macOS hosts (nix-darwin). Their home is the same as the standalone
          # output, through home-manager's nix-darwin module.
          darwinConfigurations = builtins.listToAttrs (map (host: let
            system = getSystem host;
            inherit (pkgss system) pkgs pkgs-hot pkgs-stable;
            hmConfig = import ./modules/home-manager/config.nix {
              inherit utilz inputs pkgs pkgs-hot pkgs-stable;
              inherit (pkgs) nur;
              config.vars = vars pkgs;
              flake = self;
            };
          in {
            name = host;
            value = withSystem system (_:
              inputs.nix-darwin.lib.darwinSystem {
                specialArgs = {
                  inherit inputs utilz;
                  flake = self;
                  host-name = utilz.sanitizeHostName host;
                };
                modules = [
                  inputs.home-manager.darwinModules.home-manager
                  {
                    home-manager =
                      hmConfig
                      // {
                        useGlobalPkgs = false;
                        useUserPackages = true;
                        sharedModules = hmConfig.sharedModules ++ homeOptsModules;
                      };
                  }
                  ./hosts/${host}/darwin.nix
                ];
              });
          }) ["idunn"]);

          nixosConfigurations =
            builtins.listToAttrs (
              utilz.mods.eachX hosts (
                host: let
                  system = getSystem host;
                in {
                  name = host;
                  value = mkNixosSystem host system [./hosts/${host}];
                }
              )
            )
            // devboxGuests;

          # The devbox VMs of macOS hosts that run devbox projects (see
          # dendrites/devbox/backends/lima): a NixOS machine each, made from
          # the Mac's config.
          devboxGuests =
            darwinConfigurations
            |> lib.filterAttrs (_: mac: lib.any (p: p.enable) (lib.attrValues mac.config.modules.devbox.projects or {}))
            |> lib.mapAttrs' (host: mac: let
              name = "${host}-devbox";
            in
              lib.nameValuePair name (mkNixosSystem name (lib.replaceStrings ["darwin"] ["linux"] (getSystem host)) [
                ./hosts/_common
                self.nixosModules."devbox/lima-guest"
                {modules.devbox.lima.host = mac;}
              ]));

          # `profile` is option
          mkHomeName = {
            user,
            host,
            env,
            theme,
            profile,
          }:
            "${user}-${host}-${env}-${theme}"
            + (
              if profile != ""
              then "-${profile}"
              else ""
            );

          homeConfigurations = builtins.listToAttrs (
            lib.lists.flatten (
              utilz.mods.eachX hosts (
                host: let
                  system = getSystem host;
                  inherit (pkgss system) pkgs-stable pkgs-hot pkgs;
                in
                  utilz.mods.eachX hm.users (
                    user:
                      utilz.mods.eachX (hm.envs user) (
                        utilz.mods.eachX hm.themes (
                          utilz.mods.eachX profiles (
                            profile: theme: env: let
                              hm.config = import ./modules/home-manager/config.nix {
                                inherit utilz;
                                inherit inputs;
                                inherit (pkgs) nur;
                                inherit pkgs;
                                inherit pkgs-hot;
                                inherit pkgs-stable;
                                config.vars = vars pkgs;
                                flake = self;
                              };
                            in {
                              name = mkHomeName {inherit user host env theme profile;};
                              value = withSystem (system host) (_:
                                home-manager.lib.homeManagerConfiguration (
                                  (removeAttrs hm.config ["sharedModules"])
                                  // {
                                    pkgs = (pkgss system).pkgs;
                                    modules =
                                      [
                                        (import ./home/users/${user}/home.nix)
                                        (import ./hosts/${host}/home-vars.nix)
                                        self.homeModules."themes/${theme}"
                                        # (import ./profiles/${profile}/home.nix)
                                        (_: {
                                          settings = {
                                            enable = lib.mkDefault true;
                                            uiEnv = lib.mkDefault env;
                                          };
                                          themes = {
                                            ${theme}.enable = true;
                                          };
                                        })
                                        (_: {
                                          # Let Home Manager install and manage itself.
                                          programs.home-manager.enable = true;

                                          nix.package = pkgs.nix;
                                        })
                                      ]
                                      ++ homeOptsModules
                                      ++ hm.config.sharedModules;
                                  }
                                ));
                            }
                          )
                        )
                      )
                  )
              )
            )
          );
        in {
          inherit nixosConfigurations;
          inherit darwinConfigurations;
          inherit homeConfigurations;

          meta = {
            inherit hosts;
            hm = rec {
              inherit (hm) users themes;
              envs = builtins.listToAttrs (
                map (u: {
                  name = u;
                  value = hm.envs u;
                })
                users
              );
            };

            outputs = {
              nixosConfigurations = builtins.attrNames nixosConfigurations;
              darwinConfigurations = builtins.attrNames darwinConfigurations;
              homeConfigurations = builtins.attrNames homeConfigurations;
            };
          };
        };
      };
    });
}
