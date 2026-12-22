{
  config,
  hostVariables,
  pkgs,
  lib,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking = {
    hostName = hostVariables.host;
  };
  services.resolved.enable = true;

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
    };
  };
  users.users.${hostVariables.username} = {
    isNormalUser = true;
    description = hostVariables.username;
    extraGroups = ["wheel"];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDER0VVHXqwWICf8HfG2+vV4VCAspv71m9M8y7bWpLTZ zerrox@desktop"
    ];
  };
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDER0VVHXqwWICf8HfG2+vV4VCAspv71m9M8y7bWpLTZ zerrox@desktop"
  ];
  security.sudo.wheelNeedsPassword = false;

  environment.systemPackages = with pkgs; [
    wget
    curl
    git
    htop
    smartmontools
    kitty.terminfo
  ];

  fileSystems."/mnt/storage" = {
    device = "/dev/disk/by-uuid/0e760e5e-e04d-4753-8d88-3c23df639eb5";
    fsType = "ext4";
    options = ["noatime" "nofail" "x-systemd.device-timeout=10"];
  };

  # The eMMC root is only 28G: keep Docker's images/layers on the HDD.
  virtualisation.docker.daemon.settings.data-root = "/mnt/storage/docker";

  # Keep the small root from filling up with old store paths.
  nix.optimise.automatic = true;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = lib.mkForce "--delete-older-than 14d";
  };
  services.journald.extraConfig = "SystemMaxUse=200M";

  systemd.services = (lib.genAttrs [
    # infra
    "caddy"
    "acme-lab.zerrox-sec.com"
    "tailscaled"
    "sshd"
    "fail2ban"
    "smartd"
  
    # databases
    "postgresql"
    "redis-immich"
    "redis-paperless"
    "couchdb"
  
    # services
    "pocket-id"
    "immich-server"
    "immich-machine-learning"
    "paperless-web"
    "paperless-consumer"
    "paperless-scheduler"
    "paperless-task-queue"
    "opencloud"
    "coolwsd" # Collabora
    "nginx" # FreshRSS
    "phpfpm-freshrss"
    "protonmail-bridge"
    "home-assistant"
    "mosquitto"
    "adguardhome"
    "searx"
  ] (_: { onFailure = ["notify-failure@%n.service"]; })) // {
    docker.unitConfig.RequiresMountsFor = ["/mnt/storage"];
  };

  modules.software.immich = {
    mediaLocation = "/mnt/storage/immich";
    uid = 996;
    gid = 996;
  };

  modules.software.immich.oidc = {
    enable = true;
    clientId = "bf064a16-2853-4904-934d-3b34fb6d0d76";
  };

  modules.software.opencloud = {
    stateDir = "/mnt/storage/opencloud";
    uid = 994;
    gid = 994;
    oidc = {
      enable = true;
      clientId = "377aef83-987e-4b4e-a9de-2d2cd9ce38db";
    };
  };

  modules.software.paperless-ngx = {
    mediaDir = "/mnt/storage/paperless/media";
    consumptionDir = "/mnt/storage/paperless/consume";
    consumerPolling = 60;
    emailCertificateFile = config.modules.software.protonmail-bridge.certFile;
    oidc = {
      enable = true;
      clientId = "d8d74404-09ae-42f9-9e72-7b2308d04303";
    };
  };

  modules.software.protonmail-bridge.enable = true;

  modules.software.tailscale = {
    exitNode = true;
    subnetRoutes = ["192.168.178.0/24"];
    useSSH = true;
    domain = "lab.zerrox-sec.com";
  };

  modules.software.smart-home.desktop = {
    mac = "30:56:0f:71:73:4d";
    host = "192.168.178.108";
  };

  modules.software.adguard.tailnetIP = "100.121.95.15";

  modules.software.proton-exit = {
    nodes.proton-ch.country = "Switzerland";
    lanSubnets = ["192.168.178.0/24"];
    # Sends all AdGuard lookups through Proton. No fallback if the tunnel is down.
    dnsNode = "proton-ch";
  };

  services.smartd.enable = true;

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = lib.mkForce "de_DE.UTF-8";
  nixpkgs.config.allowUnfree = true;
  system.stateVersion = hostVariables.stateVersion;
}
