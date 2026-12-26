{ config, ... }:
{
  flake.modules.darwin.profile-gaming = {
    home-manager.users.${config.userName}.imports = [
      config.flake.modules.homeManager.profile-gaming
    ];
    homebrew.casks = [
      "parsec"
      "moonlight"
      "steam"
      "nvidia-geforce-now"
      "prismlauncher"
      "crossover"
      "porting-kit"
      "inputconfig"
    ];

    # Float games instead of tiling them, so their own fullscreen/borderless
    # modes work. Matches on path, so new Steam and Wine games need no entry.
    services.aerospace.settings.on-window-detected = [
      {
        "if" = builtins.concatStringsSep " || " [
          "test %{app-exec-path} ~= steamapps/common" # Native Steam games
          "test %{app-exec-path} ~= /wine" # Porting Kit and CrossOver
          "test %{app-exec-path} ~= PrismLauncher/java" # Minecraft
          "test %{app-bundle-id} = com.nvidia.gfnpc.mall" # GeForce NOW
          "test %{app-bundle-id} = com.moonlight-stream.Moonlight"
        ];
        run = "layout floating";
      }
    ];
  };

  flake.modules.homeManager.profile-gaming = { pkgs, lib, ... }: {
    home.packages =
      (with pkgs; [
        toipe
        ttyper
        cbonsai
        cmatrix
        kittysay
        neo-cowsay
      ])
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux (
        builtins.filter (lib.meta.availableOn pkgs.stdenv.hostPlatform) (
          with pkgs;
          [
            parsec-bin
          ]
        )
      );
  };
}
