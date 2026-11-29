# Nix configuration flake

Personal NixOS and nix-darwin configuration using flake-parts and the dendritic
module pattern. `flake.nix` is generated from `modules/`; edit input declarations
there rather than editing the generated file directly.

| Host | Platform | Selection |
| --- | --- | --- |
| Luna | `aarch64-darwin` | Full |
| Saguaro | `aarch64-darwin` | Full |
| Sol | `aarch64-darwin` | Core, dev and creative |
| Cholla | `aarch64-linux` (Asahi) | NixOS desktop and full Home Manager |
| Fishhook | `x86_64-linux` (Proxmox LXC) | NixOS server and CLI Home Manager |

## Setup and switching

Clone to `~/nix-config`: Home Manager's Neovim and Karabiner configurations use
out-of-store links to this checkout. The configured account is `kaktus`.
The Macs use Determinate Nix with `nix.enable = false`.

Provision user and system identities using [the secrets guide](docs/secrets.md)
before activation. For a new Mac, follow [the migration checklist](docs/luna-migration.md).

```sh
nh darwin build ~/nix-config --hostname luna
nh darwin switch ~/nix-config --hostname luna
# NixOS, on the target host:
nh os switch ~/nix-config --hostname fishhook
```

Use the desired hostname. A successful Nix build does not guarantee successful
Homebrew installation or runtime secret decryption during activation.

## Package ownership and profiles

Nix owns CLI tools, fonts, configuration, and project toolchains. AeroSpace uses
its native nix-darwin service. Other macOS GUI apps use Homebrew casks, with
Tenacity, qBittorrent, Xournal++, and mpv retained as Nix exceptions.
Home Manager keeps supported app settings without duplicating cask installs.
Font Awesome is installed through `fonts.packages` to avoid an incompatible
Homebrew cask stanza.

- [Profile selection and package placement](docs/profiles.md)
- [macOS app ownership and post-switch helpers](docs/macos-gui-apps.md)
- [Local English/Bokmål writing checks](docs/writing.md)
- [SOPS enrollment, recovery, and rotation](docs/secrets.md)
- [Repository maintenance notes](docs/MEMORY.md)
- [Remaining proposals](docs/todo-audit.md)

Homebrew taps are immutable and pinned by tack. Activation does not
update or upgrade packages, but `cleanup = "uninstall"` removes unselected
managed packages. Individual apps may have their own update mechanisms.

## Development and validation

`direnv allow` loads the default devenv shell; alternatively use `nix develop`.
It provides `napply`, `nfmt`, `ncheck`, formatting hooks, and a staged Gitleaks
hook. Project shells are `go`, `rust`, `jvm`, `python`, `web`, `infra`, and `c`:

```sh
nix develop .#rust
nix fmt
nix flake check --no-build
nix build .#checks.aarch64-darwin.profile-policy .#checks.aarch64-darwin.secrets
python3 scripts/check-brew-casks.py luna
```

The cask checker requires macOS and Homebrew; it loads pinned definitions
without installing apps. `--no-build` evaluates checks but does not execute
check derivations. Cholla's full system requires its Asahi firmware location;
cross-platform outputs may need a builder for their architecture.

GitHub Actions builds the `x86_64-linux` checks and evaluates every host on
pushes to `main` and pull requests. It does not build hosts, run the cask
checker, or test activation. Dependabot updates only the workflow's actions.

Track new files before evaluating the Git-backed flake. In a colocated Jujutsu
checkout, `jj status` snapshots them into the working-copy change. Named project
shells share this repository's pins; projects needing independent versions
should keep their own flakes and locks.

Inputs are pinned with [tack](https://github.com/manic-systems/tack), not
`flake.lock`. Edit `.tack/pins.toml`; tack writes `.tack/pins.lock.json` and the
resolver `.tack/default.nix`. Do not edit those two by hand. Run tack from the
dev shell:

```sh
tack look                  # show available updates without changing anything
tack update                # update every pin
tack update brew           # update one group or pin
tack freeze nixpkgs        # skip a pin in group and full updates
tack unfreeze nixpkgs
tack undo                  # revert the last tack change
tack add NAME URL          # add a pin; move it into a group in pins.toml
tack tree                  # show pins and what they follow
tack dedup                 # find duplicate transitive inputs
```

Groups are `system`, `brew`, and `dev`. Stylix depends on home-manager options
and JetBrains plugins on nixpkgs IDE versions, so both stay in `system`. `[all_follow]` points every
matching transitive input at our pin. Naming a frozen pin explicitly still
updates it. After updating the `tack` pin, reload the dev shell and run
`tack init --resolver` to refresh the resolver.

GitHub allows 60 API requests per hour without a token; past that, tack reports
`FAILED: auth`. Nix and tack read a read-only token from SOPS to raise the
limit. See [GitHub token](docs/secrets.md#github-token).

`nix flake check` does not build hosts, so also run `nh darwin build .` or
`nh os build .` before switching. `nix flake update` does not update these pins. `flake.lock` holds only
`devenv-root`, which `.envrc` overrides. Use `inputs`, not `self.inputs` or
`inputs'`, to reach pins from modules. After an update, check Homebrew
implementation/tap compatibility as well as Nix evaluation.
`update.sh` formats, checks, switches the current host (by hostname, Darwin or
NixOS), offers Homebrew upgrades on macOS, and optionally runs cleanup; it does
not update input pins. Homebrew upgrades use
the pinned taps and stay separate from activation.

## Wallpaper

All Darwin hosts use the image selected by `stylix.image` in
`modules/features/stylix.nix`, currently `assets/wallpapers/spacegirl.png`.
Home Manager's `desktoppr` integration applies it during activation and at
graphical login, scaled to fill each screen. Add and track a new image, update
that path, and switch. Manual wallpaper changes are overwritten on login.

## Architecture and resources

`inputs.import-tree ./modules` loads the module declarations.
`flake.modules.<class>.<feature>` registers modules for `darwin`, `nixos`, or
`homeManager`; host outputs are constructed in `modules/hosts/targets.nix`.
Ordinary Nix data and check expressions belong outside this import tree.
`archive/unused-modules` is inactive and retained for reference.

- [flake-parts](https://flake.parts)
- [Dendritic design](https://github.com/Doc-Steve/dendritic-design-with-flake-parts)
- [Dendrix](https://dendrix.oeiuwq.com)
- [tack pin reference](https://github.com/manic-systems/tack/blob/v2.0.0/docs/pins-toml.md)
- [Nix cheat sheet](https://jdheyburn.co.uk/blog/nix-cheat-sheet)
