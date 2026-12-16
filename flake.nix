{
  description = "Kaktus nix flake";

  # Every input is pinned in .tack/pins.toml.
  outputs =
    { self }:
    let
      inputs = import ./.tack // {
        inherit self;
      };
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
