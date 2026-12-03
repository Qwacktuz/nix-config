{
  flake.modules.homeManager.gpu-monitor =
    { pkgs, ... }:
    {
      # Newer nixpkgs has one `nvtop` for every GPU family and deprecates
      # `nvtopPackages`. Fall back while the pinned nixpkgs predates it.
      home.packages = [
        (pkgs.nvtop
          or (if pkgs.stdenv.hostPlatform.isDarwin then pkgs.nvtopPackages.apple else pkgs.nvtopPackages.full)
        )
      ];
    };
}
