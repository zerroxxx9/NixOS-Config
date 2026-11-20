let
  default = import ../../variables/defaultVariables.nix;
in
  default
  // {
    username = "zerrox";
    host = "homelab";
    system = "x86_64-linux";
    stateVersion = "25.11";
    # Target disk for the declarative layout in ./disko.nix. Verify with `lsblk`
    # before reinstalling; can be overridden with `disko-install --disk main <dev>`.
    diskDevice = "/dev/nvme0n1";
    permittedInsecurePackages = ["immich-2.7.5"];
    modules =
      default.modules
      // {
        console =
          default.modules.console
          // {
            fish = true;
          };
        driver =
          default.modules.driver
          // {
            nvidia = false;
            amdgpu = false;
          };
        gui =
          default.modules.gui
          // {
            gnome = false; #Kein GUI
          };
        security =
          default.modules.security
          // {
            agenix = true;
          };
        software =
          default.modules.software
          // {
            collabora = true;
            docker = true;
            couchdb = true;
            git = true;
            immich = true;
            noisetorch = false; #Kein Audio
            tailscale = true;
            opencloud = true;
            paperless-ngx = true;
            fail2ban = true;
            freshrss = true;
            learninghub = true;
          };
        systemSettings =
          default.modules.systemSettings
          // {
            bootanimation = false;
            gaming = false;
            nas = true;
            virtualization = false;
          };
      };
  }
