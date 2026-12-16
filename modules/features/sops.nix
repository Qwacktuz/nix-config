{ inputs, ... }:
{
  flake.modules.homeManager.sops =
    { config, pkgs, ... }:
    {
      imports = [ inputs.sops-nix.homeManagerModules.sops ];

      home.packages = with pkgs; [
        sops
        age
        ssh-to-age
      ];

      home.sessionVariables = {
        SOPS_AGE_KEY_FILE = config.sops.age.keyFile;
        TACK_NIX_CONF_TOKENS = "1";
      };

      xdg.configFile."nix/nix.conf".text = ''
        !include ${config.sops.secrets.nix_access_tokens.path}
      '';

      sops = {
        defaultSopsFile = ../../secrets/home.yaml;
        validateSopsFiles = true;
        age = {
          keyFile = "${config.xdg.configHome}/sops/age/keys.txt";
          generateKey = false;
          sshKeyPaths = [ ];
        };
        secrets = {
          ssh_config = {
            mode = "0600";
            key = if config.local.protonPassSshAgent.enable then "ssh_config_proton" else "ssh_config";
          };
          obsidian_workspaces.mode = "0600";
          nix_access_tokens.mode = "0600";
        };
      };
    };
}
