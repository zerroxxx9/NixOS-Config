{
  config,
  lib,
  ...
}: let
  cfg = config.modules.software.proton-exit;
  inherit (lib) mkOption types;

  secretsDir = "/var/lib/secrets/proton-exit";
  vpnEnv = name: "${secretsDir}/${name}.env";
  tsEnv = "${secretsDir}/tailscale.env";
  onFailure = lib.optional config.modules.software.ntfy.enable "notify-failure@%n.service";
in {
  options.modules.software.proton-exit = {
    enable = lib.mkEnableOption "Tailscale exit nodes that leave through Proton VPN";

    nodes = mkOption {
      type = types.attrsOf (types.submodule {
        options.country = mkOption {
          type = types.str;
          example = "Switzerland";
          description = "Proton server country, spelled as in gluetun's server list.";
        };
      });
      default = {};
      description = "Exit nodes, keyed by their Tailscale hostname. Each needs its own Proton WireGuard key.";
    };

    lanSubnets = mkOption {
      type = types.listOf types.str;
      default = [];
      description = ''
        LAN ranges the containers may reach outside the VPN tunnel, so that
        Tailscale clients at home get a direct connection instead of a detour through Proton.
      '';
    };

    dnsNode = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "proton-ch";
      description = ''
        Node whose tunnel carries all AdGuard Home upstream lookups. There is no
        fallback on purpose: if the tunnel is down, AdGuard only answers from
        its cache and local rewrites.
      '';
    };

    dnsPort = mkOption {
      type = types.port;
      default = 5335;
      description = "Loopback port on which the DNS server of `dnsNode` is published.";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      assertions = [
        {
          assertion = cfg.dnsNode == null || cfg.nodes ? ${cfg.dnsNode};
          message = "modules.software.proton-exit.dnsNode must be one of modules.software.proton-exit.nodes.";
        }
      ];

      boot.kernelModules = ["wireguard"];
      systemd.tmpfiles.rules = ["d ${secretsDir} 0700 root root -"];

      virtualisation.oci-containers = {
        backend = "podman";
        containers = lib.mkMerge (lib.mapAttrsToList (name: node: {
            # Owns the network namespace. Its firewall is the kill switch: only
            # the VPN tunnel (and lanSubnets) may be used for outgoing traffic.
            "gluetun-${name}" = {
              image = "docker.io/qmcgaw/gluetun:v3.41.3";
              environment = {
                VPN_SERVICE_PROVIDER = "protonvpn";
                VPN_TYPE = "wireguard";
                SERVER_COUNTRIES = node.country;
                # Large enough for Tailscale packets (1340 bytes) without fragmentation.
                WIREGUARD_MTU = "1380";
                FIREWALL_OUTBOUND_SUBNETS = lib.concatStringsSep "," cfg.lanSubnets;
                DNS_UPSTREAM_RESOLVER_TYPE = "dot";
                DNS_UPSTREAM_RESOLVERS = "quad9";
                BLOCK_MALICIOUS = "off"; # AdGuard does the filtering
                TZ = "Europe/Berlin";
              };
              environmentFiles = [(vpnEnv name)];
              capabilities.NET_ADMIN = true;
              devices = ["/dev/net/tun:/dev/net/tun"];
              ports = lib.optionals (cfg.dnsNode == name) [
                "127.0.0.1:${toString cfg.dnsPort}:53/udp"
                "127.0.0.1:${toString cfg.dnsPort}:53/tcp"
              ];
              # Keeps the router's resolver out of the container.
              extraOptions = ["--dns=1.1.1.1"];
            };

            "ts-${name}" = {
              image = "docker.io/tailscale/tailscale:stable";
              dependsOn = ["gluetun-${name}"];
              environment = {
                TS_HOSTNAME = name;
                TS_STATE_DIR = "/var/lib/tailscale";
                TS_AUTH_ONCE = "true";
                TS_USERSPACE = "true";
                TS_ACCEPT_DNS = "false";
                TS_EXTRA_ARGS = "--advertise-exit-node";
              };
              environmentFiles = [tsEnv];
              volumes = ["ts-${name}:/var/lib/tailscale"];
              networks = ["container:gluetun-${name}"];
            };
          })
          cfg.nodes);
      };

      systemd.services = lib.mkMerge (lib.mapAttrsToList (name: _: {
          "podman-gluetun-${name}" = {
            inherit onFailure;
            unitConfig = {
              ConditionPathExists = [(vpnEnv name) tsEnv];
              # A new gluetun container means a new namespace, so bring
              # Tailscale back up whenever gluetun is running again.
              Upholds = ["podman-ts-${name}.service"];
            };
          };
          "podman-ts-${name}" = {
            inherit onFailure;
            bindsTo = ["podman-gluetun-${name}.service"];
            unitConfig.ConditionPathExists = [(vpnEnv name) tsEnv];
          };
        })
        cfg.nodes);
    }

    (lib.mkIf (cfg.dnsNode != null) {
      services.adguardhome.settings.dns = {
        upstream_dns = lib.mkForce ["127.0.0.1:${toString cfg.dnsPort}"];
        bootstrap_dns = lib.mkForce ["127.0.0.1:${toString cfg.dnsPort}"];
        fallback_dns = lib.mkForce [];
      };
    })
  ]);
}
