{ inputs, ... }:
{
  flake.modules.darwin.stylix =
    { config, lib, ... }:
    let
      wallpaper = config.stylix.image;
    in
    {
      imports = [ inputs.stylix.darwinModules.stylix ];

      stylix.enable = true;
      stylix.enableReleaseChecks = false;
      stylix.base16Scheme = import ../../assets/themes/catppuccin-mocha.nix;
      # Replace this path to select a different wallpaper for all Darwin hosts.
      stylix.image = ../../assets/wallpapers/spacegirl.png;

      home-manager.sharedModules = [
        (
          { config, lib, ... }:
          {
            # River does not run on macOS. Its target still sets the renamed
            # wayland.windowManager.river option and warns on every eval:
            # https://github.com/nix-community/stylix/issues/2582
            stylix.targets.river.enable = false;

            programs.desktoppr = {
              enable = true;
              settings = {
                picture = wallpaper;
                scale = "fill";
                setOnlyOnce = false;
              };
            };

            launchd.agents.wallpaper = {
              enable = true;
              config = {
                ProgramArguments = [
                  (lib.getExe config.programs.desktoppr.package)
                  "manage"
                ];
                RunAtLoad = true;
                LimitLoadToSessionType = "Aqua";
              };
            };
          }
        )
      ];

      stylix.opacity.terminal = 0.7; # same as ghostty.nix

    };
}
