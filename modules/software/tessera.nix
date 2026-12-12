{ config, lib, pkgs, ... }:

let
  cfg = config.modules.software.tessera;
  dataDir = "/mnt/storage/tessera";
  lanIp   = "192.168.178.121";
in
{
  options.modules.software.tessera.enable = lib.mkEnableOption "tessera (ESP screens)";

  config = lib.mkIf cfg.enable {
    virtualisation.oci-containers.backend = "podman";

    virtualisation.oci-containers.containers.esp-screens = {
      image = "ghcr.io/maxgramser/homeassistant_espscreen:latest";

      extraOptions = [ "--network=host" ];

      environment = {
        SCREEN_DEV        = "1";
        HA_API            = "http://127.0.0.1:8123/api";
        HA_TOKEN_FILE     = "/run/secrets/ha_token";
        ESPHOME_CONFIG    = "/config";
        SCREEN_DATA       = "/data";
        SCREEN_CAMERA_URL = "http://${lanIp}:8098";
      };

      volumes = [
        "${dataDir}/esphome:/config"
        "${dataDir}/data:/data"
        "${dataDir}/ha_token:/run/secrets/ha_token:ro"
      ];
    };

    systemd.tmpfiles.rules = [
      "d ${dataDir}         0750 root root -"
      "d ${dataDir}/esphome 0750 root root -"
      "d ${dataDir}/data    0750 root root -"
    ];

    systemd.services.podman-esp-screens.unitConfig = {
      RequiresMountsFor = [ dataDir ];
      ConditionPathExists = "${dataDir}/ha_token";
    };

    networking.firewall.allowedTCPPorts = [ 8098 ];
  };
}
