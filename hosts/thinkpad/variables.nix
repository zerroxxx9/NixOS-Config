let
  default = import ./../../variables/defaultVariables.nix;
in
  default
  // {
    host = "thinkpad";
    modules =
      default.modules
      // {
        driver =
          default.modules.driver
          // {
            amdgpu = true;
          };
        software =
          default.modules.software
          // {
            noisetorch = true;
            obsidian = true;
            lmstudio = true;
            tailscale = true;
            vesktop = true;
            spicetify = true;
            vscode = true;
          };
        gui =
          default.modules.gui
          // {
            gnome = true;
            hyprland = false;
          };
        security =
          default.modules.security
          // {
            yubikey = false;
            agenix = false;
          };
      };
    git =
      default.git
      // {
        includes = [
          {
            path = "~/Dev/.gitconfig";
            condition = "gitdir:~/Dev/";
          }
        ];
      };
    gnome =
      default.gnome
      // {
        idle-delay = 300;
      };
  }
