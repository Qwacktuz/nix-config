{ inputs, lib, ... }:
{
  # Provides the flake.modules option used by every feature module.
  imports = [ inputs.flake-parts.flakeModules.modules ];

  systems = lib.intersectLists [
    "aarch64-darwin"
    "aarch64-linux"
    "x86_64-linux"
  ] (import inputs.systems);
}
