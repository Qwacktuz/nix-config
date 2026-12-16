{ lib, config, ... }:
{
  flake.modules.homeManager.ssh-client =
    { config, pkgs, ... }:
    let
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      isLinux = pkgs.stdenv.hostPlatform.isLinux;
      agent = config.local.protonPassSshAgent.enable;
      protonAgent = "${config.home.homeDirectory}/.ssh/proton-pass-agent.sock";
      brewPrefix = if pkgs.stdenv.hostPlatform.isAarch64 then "/opt/homebrew" else "/usr/local";
      agentArgs = [
        "ssh-agent"
        "start"
        "--vault-name"
        "Homelab"
        "--socket-path"
        protonAgent
        "--refresh-interval"
        "300"
      ];
    in
    {
      # Serve software SSH keys from Proton Pass instead of files on disk.
      # Hosts that select ssh-private-keys turn this on.
      options.local.protonPassSshAgent.enable = lib.mkEnableOption "the Proton Pass SSH agent";

      config = {
        home.sessionVariables = lib.optionalAttrs agent {
          SSH_AUTH_SOCK = protonAgent;
        };

        # macOS keeps pass-cli from Homebrew; Linux uses the nixpkgs build.
        home.packages = lib.optionals (agent && isLinux) [ pkgs.proton-pass-cli ];

        systemd.user.services.proton-pass-ssh-agent = lib.mkIf (agent && isLinux) {
          Unit.Description = "Proton Pass SSH agent";
          Service = {
            ExecStart = lib.escapeShellArgs ([ (lib.getExe pkgs.proton-pass-cli) ] ++ agentArgs);
            Environment = [ "PROTON_PASS_NO_UPDATE_CHECK=1" ];
            Restart = "always";
            RestartSec = 60;
          };
          Install.WantedBy = [ "default.target" ];
        };

        launchd.agents.proton-pass-ssh-agent = lib.mkIf (agent && isDarwin) {
          enable = true;
          config = {
            ProgramArguments = [ "${brewPrefix}/bin/pass-cli" ] ++ agentArgs;
            EnvironmentVariables = {
              HOME = config.home.homeDirectory;
              PATH = "${brewPrefix}/bin:/usr/bin:/bin:/usr/sbin:/sbin";
            };
            RunAtLoad = true;
            KeepAlive = true;
            ThrottleInterval = 60;
            StandardOutPath = "${config.home.homeDirectory}/Library/Logs/proton-pass-ssh-agent.log";
            StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/proton-pass-ssh-agent.error.log";
          };
        };

        programs.ssh = {
          enable = true;
          enableDefaultConfig = false;

          includes = [
            ''"${config.sops.secrets.ssh_config.path}"''
            "~/.orbstack/ssh/config"
          ];

          settings = {
            # Global defaults
            "*" = {
              ServerAliveInterval = 60;
              ServerAliveCountMax = 3;
              ForwardAgent = false;
              ForwardX11 = false;
              IdentitiesOnly = true;
              AddKeysToAgent = if agent then "no" else "yes";
              ControlMaster = "auto";
              ControlPath = "~/.ssh/cm-%r@%h:%p";
              ControlPersist = "10m";
              TCPKeepAlive = "yes";
              ConnectTimeout = "10";
              StrictHostKeyChecking = "accept-new";
              IgnoreUnknown = "UseKeychain";
              UseKeychain = if isDarwin then "no" else "yes";
              VisualHostKey = "yes";
              UserKnownHostsFile = "~/.ssh/known_hosts";
            }
            // lib.optionalAttrs agent {
              IdentityAgent = protonAgent;
            };

            # Git providers
            "github.com" = {
              HostName = "github.com";
              User = "git";
              IdentitiesOnly = true;
              IdentityFile = [
                "~/.ssh/github_id_ed25519${lib.optionalString agent ".pub"}"
                "~/.ssh/kaktus_id_ed25519_sk"
                "~/.ssh/kaktus_id_ed25519_sk_backup"
              ];
            };

            "gitlab.com" = {
              HostName = "gitlab.com";
              User = "git";
              IdentitiesOnly = true;
              IdentityFile = [
                "~/.ssh/gitlab_id_ed25519${lib.optionalString agent ".pub"}"
                "~/.ssh/kaktus_id_ed25519_sk"
                "~/.ssh/kaktus_id_ed25519_sk_backup"
              ];
            };
          };
        };
      };
    };

  flake.modules.nixos.ssh-server = {
    services.openssh = {
      ports = [ 22 ]; # security through not-obscurity
      enable = true;
      settings = {
        AllowUsers = lib.mkDefault [
          config.userName
        ];
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = lib.mkDefault "no";
        X11Forwarding = false;
        PubkeyAuthentication = true;
        ChallengeResponseAuthentication = false;
        MaxAuthTries = 3;
        ClientAliveInterval = 300;
        ClientAliveCountMax = 2;
      };
    };
  };
}
