{
  inputs,
  config,
  lib,
  flake,
  ...
}:
with lib; let
  inherit (config.vars.hosts.lifbrasir) fqdns;
in {
  imports = [
    inputs.private.nixosModules."lifbrasir"
    flake.nixosModules."lichess-bot"
    flake.nixosModules."sparky-fitness"
    flake.nixosModules.ghostfolio
    flake.nixosModules."actual-budget"
    flake.nixosModules.pairdrop
    flake.nixosModules."obsidian-relay"
    flake.nixosModules.harmonia
    flake.nixosModules.sessrumnir
    flake.nixosModules.cache-builder
    flake.nixosModules.failure-notify
    flake.nixosModules.backup
    flake.nixosModules.sops

    ../_common/configuration.nix

    ./mount.nix
    ./keys.nix
    ./bootloader.nix
    ./networking.nix
  ];

  users = {
    root.enable = true;
  };

  sops = {
    enable = true;
    enableYubikeyIntegration = false;
    identities = [
      {
        name = "lifbrasir.age";
        file = "/root/.config/sops/age/keys.txt";
      }
    ];
    yubiIdentities = [
      rec {
        name = "yubi-1/age-yubikey-identity-ca0b293d.txt";
        file = ../../yubis/${name};
      }
      rec {
        name = "yubi-2/age-yubikey-identity-7432b76e.txt";
        file = ../../yubis/${name};
      }
    ];
  };

  modules = {
    home-manager.enable = true;

    lid = {
      enable = true;
      dontTurnOffWhenClosed = true;
    };

    battery.enable = true;

    nginx.enable = true;

    harmonia = {
      enable = true;
      fqdn = {
        dn = "cache.${fqdns.primary.dn}";
        acmeHost = fqdns.primary.dn;
      };
    };

    # nobody waits on this one, so it can grind away here at the bottom of the
    # scheduler. interactive builds stay on whichever machine is asking.
    cache-builder = {
      enable = true;
      # the clanker dendrite's skills; read only deploy key in .private
      githubDeployKey.repo = "WorkSimple-GmbH/skills";
    };

    # push notification to my phone when any service fails
    failure-notify.enable = true;

    # Everything on store-1, onto store-2 whenever it's plugged in. The
    # password is set in .private.
    backup = {
      enable = true;
      paths = ["/mnt/store-1"];
      exclude = ["/mnt/store-1/lost+found"];
      quiesceMounts = ["/mnt/store-1"];
      disks.store-2.mountPoint = "/mnt/store-2";
    };

    # Accept paths signed by the pushing machines. This store refuses unsigned
    # paths even over an authenticated ssh connection, so without this the
    # pushes bounce. Deliberately not a `caches` entry: that would also make
    # this host substitute from itself.
    nix.trustedKeys = ["dots-push-1:hzd69RP0e91oOy6HkRWlHBIKQa2QCAjo95+gsQlLT64="];

    vaultwarden = {
      enable = true;
      fqdn = {
        dn = "vw.${fqdns.primary.dn}";
        acmeHost = fqdns.primary.dn;
      };
    };

    dynIp-updater = {
      afraid = {
        enable = false;
        domains = ["oq.404.mn"];
      };
      cloudflare = {
        enable = true;
        # Resolvable by anyone, routed only by the tunnel: the name for what is
        # reachable over the VPN alone, like ssh on port 22.
        # Until this has run once, the `*.07112025.xyz` wildcard answers with
        # the public IP (port 22 closed), so a fresh lifbrasir is deployed by
        # address: `lifbrasir=10.100.0.1 dots-lifbrasir switch`.
        # The Fritzbox drops private answers unless the name is a DNS rebind
        # protection exception; this one is.
        # Not split DNS: that would mean per-client forwarding on every
        # resolver (dnscrypt-proxy, dnsmasq, Windows under WSL) for names that
        # already work publicly.
        staticRecords = with config.vars.hosts.lifbrasir; {
          ${vpnFqdn} = vpnIp;
          # VPN-only like vpnFqdn, so it needs the same rebind exception.
          ${config.modules.ghostfolio.fqdn.dn} = vpnIp;
          ${config.modules."actual-budget".fqdn.dn} = vpnIp;
        };
      };
    };

    gitea = {
      enable = true;
      fqdn = {
        dn = "git.${fqdns.primary.dn}";
        acmeHost = fqdns.primary.dn;
      };
      anubis.enable = false;
      # Port 22 on this machine is the system sshd, VPN and LAN only. Git over
      # SSH runs on gitea's own server instead, and the Fritzbox forwards the
      # public port 22 to it, so clients keep plain `gitea@git...:` URLs.
      # That only holds while every client reaches git.<domain> through the
      # router: no local DNS override may send it straight here.
      sshPort = 2222;
      sshPublicPort = 22;
    };

    immich = {
      enable = true;
      fqdn = {
        dn = "immich.${fqdns.primary.dn}";
        acmeHost = fqdns.primary.dn;
      };
    };

    postgresql = {
      enable = true;
    };

    mysql = {
      enable = true;
    };

    acme = {
      enable = true;
      certs = {
        "07112025.xyz" = {
          registrar = "cloudflare";
          cloudflareInfos.tokenFile = mkDefault (throw "should be configured in .private");
        };
      };
    };

    docker = {
      serviceDataDir = "/mnt/store-1/services/docker";
    };

    avahi = {
      enable = true;
    };

    dashboard = {
      enable = true;
    };

    ssh-service = {
      enable = true;
      keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHGSLpGhb4X7V6eDVqXq9uzUth9xfHJsSugmOZzS+qt1 user@Linus-PC"
        # used only by the nix-cache-push drain service, so it is locked to the
        # nix protocol and cannot be used to get a shell here.
        ''command="nix-daemon --stdio",restrict ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBwYS/o7jjpBKQFSSDyoxaI/9gTG4nMOW/kW0fjDRxyN dots-cache-push''
      ];
    };

    obsidian-livesync = {
      enable = false;
      # admin page: fqdn/_utils/index.html
      couchdb = {fqdn = fqdns.primary.dn;};
    };

    wireguard-service = {
      enable = true;
      externalInterface = "eno1";
    };

    nextcloud = {
      enable = true;
      storagePath = "/mnt/store-1/services/nextcloud";
      primaryFqdn = "nextcloud.${fqdns.primary.dn}";
      acmeHost = fqdns.primary.dn;
      localFqdns = [
        "lifbrasir"
        "192.168.178.50"
      ];
    };

    vikunja = {
      enable = true;
      serviceDataDir = "/mnt/store-1/services/vikunja";
      primaryFqdn = "vikunja.${fqdns.primary.dn}";
      acmeHost = fqdns.primary.dn;
    };

    sparky-fitness = {
      enable = true;
      stateDir = "/mnt/store-1/services/sparky-fitness";
      fqdn = {
        dn = "fitness.${fqdns.primary.dn}";
        acmeHost = fqdns.primary.dn;
      };
      extraEnvironment = {
        SPARKY_FITNESS_DISABLE_SIGNUP = "true";
      };
    };

    # financial data: only over the VPN. Its name resolves to vpnIp (see
    # staticRecords), so the split tunnel routes it.
    ghostfolio = {
      enable = true;
      fqdn = {
        dn = "depot.${fqdns.primary.dn}";
        acmeHost = fqdns.primary.dn;
      };
      allowFrom = [config.vars.hosts.lifbrasir.vpnNet];
    };

    # same as ghostfolio: VPN only
    actual-budget = {
      enable = true;
      stateDir = "/mnt/store-1/services/actual-budget";
      fqdn = {
        dn = "budget.${fqdns.primary.dn}";
        acmeHost = fqdns.primary.dn;
      };
      allowFrom = [config.vars.hosts.lifbrasir.vpnNet];
    };

    # public behind basic auth, so the phone reaches it without the VPN
    pairdrop = {
      enable = true;
      fqdn = {
        dn = "drop.${fqdns.primary.dn}";
        acmeHost = fqdns.primary.dn;
      };
    };

    obsidian-relay = {
      enable = true;
      stateDir = "/mnt/store-1/services/obsidian-relay";
      fqdn = {
        dn = "obsidian-relay.${fqdns.primary.dn}";
        acmeHost = fqdns.primary.dn;
      };
    };

    sessrumnir = {
      enable = true;
      fqdn = {
        dn = "sess.${fqdns.primary.dn}";
        aliases = ["sessrumnir.${fqdns.primary.dn}"];
        acmeHost = fqdns.primary.dn;
      };
    };

    lichess-bot = {
      enable = true;
      name = "nephrid";
      configFile = ./lichess-bot/config.yml;
      restartTriggers = [inputs.nephrid.packages.x86_64-linux.nephrid-id-nnue];
    };
  };

  # SSH only over the VPN, with a LAN fallback — not on the public internet.
  # (The ssh-service module no longer opens 22 globally; it's scoped here.)
  networking.firewall = {
    interfaces.wg_lifbrasir.allowedTCPPorts = [22];
    extraCommands = ''
      # LAN fallback: allow ssh from the home network even if the VPN is down.
      iptables -w -A nixos-fw -p tcp --dport 22 -s 192.168.178.0/24 -j nixos-fw-accept
    '';
  };

  # Swap on the spinning root disk stalls everything on it, nextcloud's cron
  # included. zram swaps into compressed RAM first; the disk swap (lower
  # priority) only takes what doesn't fit.
  zramSwap.enable = true;

  # Soft ceilings for immich on this 15G machine, so that processing a large
  # upload slows immich down instead of swapping the other services out.
  systemd.services.immich-server.serviceConfig.MemoryHigh = "5G";
  # Loading the face recognition model alone hits 3G, which throttled the
  # worker past gunicorn's 120s timeout.
  systemd.services.immich-machine-learning.serviceConfig.MemoryHigh = "4G";

  home-manager = {
    users.root = _: {
      home.file."lichess-bot/engines/nephrid".source = getExe inputs.nephrid.packages.x86_64-linux.nephrid-id-nnue;
    };
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05"; # Did you read the comment?

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";
}
