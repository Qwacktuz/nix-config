{
  description = "Kaktus nix flake";

  # Everything else is pinned in .tack/pins.toml. This stays a real input
  # because .envrc replaces it with --override-input.
  inputs.devenv-root = {
    url = "file+file:///dev/null";
    flake = false;
  };

  outputs =
    { self, devenv-root }:
    let
      inputs = import ./.tack // {
        inherit self devenv-root;
      };
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
