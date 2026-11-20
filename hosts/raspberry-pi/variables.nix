let
  default = import ../../variables/defaultVariables.nix;
in
  default
  // {
    username = "zerrox";
    host = "raspberry-pi";
    buildSystem = "x86_64-linux";
    system = "armv6l-linux";
    stateVersion = "25.11";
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
            agenix = false;
          };
        software =
          default.modules.software
          // {
            git = true;
            noisetorch = false; #Kein Audio
            tailscale = true;
          };
        systemSettings =
          default.modules.systemSettings
          // {
            bootanimation = false;
            gaming = false;
            virtualization = false;
          };
      };
  }
