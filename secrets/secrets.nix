# Recipients, die agenix-Secrets entschluesseln duerfen.
#
# Sicher im Repo:
# - age-Recipients (age1...)
# - SSH Public Keys (*.pub)
#
# Niemals im Repo:
# - private SSH keys
# - age-plugin-yubikey Identitaeten
#
# Erwartete committed Dateien:
# - recipients/zerrox-yubikey.age.pub
# - recipients/work-ssh-host-ed25519.pub
# - recipients/homelab-ssh-host-ed25519.pub
#
# Optionaler Fallback-Admin-Key:
# - recipients/zerrox-admin-ssh-ed25519.pub
let
  readRecipients = path: let
    lines =
      builtins.filter
      (line:
        builtins.isString line
        && line != ""
        && builtins.match "^[[:space:]]*#.*" line == null)
      (builtins.split "\n" (builtins.replaceStrings ["\r"] [""] (builtins.readFile path)));
  in
    if lines != []
    then lines
    else throw "Recipient file contains no usable recipients: ${toString path}";

  optionalRecipient = path:
    if builtins.pathExists path
    then readRecipients path
    else [];

  requiredRecipient = name: path:
    if builtins.pathExists path
    then builtins.head (readRecipients path)
    else throw "Missing recipient file for ${name}: ${toString path}";

  adminRecipients = let
    recipients =
      optionalRecipient ./recipients/zerrox-yubikey.age.pub
      ++ optionalRecipient ./recipients/zerrox-admin-ssh-ed25519.pub;
  in
    if recipients != []
    then recipients
    else
      throw ''
        No admin recipient configured.
        Add at least one of:
          - secrets/recipients/zerrox-yubikey.age.pub
          - secrets/recipients/zerrox-admin-ssh-ed25519.pub
      '';

  workHost = requiredRecipient "work host SSH public key" ./recipients/work-ssh-host-ed25519.pub;
  homelabHost = requiredRecipient "homelab host SSH public key" ./recipients/homelab-ssh-host-ed25519.pub;
  # Optional until the key exists: see secrets/README.md ("ZimaBlade host key").
  zimabladeHost = optionalRecipient ./recipients/zimablade-ssh-host-ed25519.pub;
in {
  # agenix uses the FILE argument as the rule key. In this repo we invoke it as
  # `agenix -e secrets/<name>.age` from the repo root, so include the `secrets/`
  # prefix in rule keys.
  "secrets/tailscale-authkey.age".publicKeys = adminRecipients ++ [homelabHost] ++ zimabladeHost;
  "secrets/chessstack-env.age".publicKeys = adminRecipients ++ [homelabHost] ++ zimabladeHost;
  "secrets/wifi-passwords.age".publicKeys = adminRecipients ++ [workHost];
  "secrets/copilot-api-key.age".publicKeys = adminRecipients ++ [workHost];
  "secrets/brave-bookmarks.age".publicKeys = adminRecipients ++ [workHost];
  "secrets/desktop-bookmarks.age".publicKeys = adminRecipients;
}
