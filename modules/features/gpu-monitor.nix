{
  flake.modules.homeManager.gpu-monitor =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.nvtop ];
    };
}
