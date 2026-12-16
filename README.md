# Nix configuration flake

Personal NixOS and nix-darwin configuration using flake-parts and the dendritic
module pattern. `flake.nix` is handwritten and loads `modules/`. Inputs are
pinned in `.tack/pins.toml`; see the [tack guide](docs/tack.md).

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

- [Pinning inputs with tack: updates, groups, freezes, and patches](docs/tack.md)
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

`direnv allow` loads the default dev shell (`mkShell` with
[git-hooks.nix](https://github.com/cachix/git-hooks.nix)); alternatively use `nix develop`.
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
`flake.lock`. Edit `.tack/pins.toml` and update one group (`system`, `brew`, or
`dev`) at a time from the dev shell:

```sh
tack look
tack update brew
nix flake check
nh darwin build .          # on Linux: nh os build .
```

`nix flake check` does not build hosts, so build before switching. Read the
[tack guide](docs/tack.md) for the full workflow. **Before adding a patch, read
[what other machines and CI need](docs/tack.md#patched-pins-on-other-machines).**

`update.sh` is the updater for every host. It pulls the checkout
(`--no-pull` skips this), formats, checks, switches the current host (by
hostname, Darwin or NixOS), offers Homebrew upgrades and reapplies Spicetify
after Spotify updates on macOS, and optionally runs cleanup. Homebrew upgrades use the pinned taps and stay separate from
activation.

To move pins, run `./update.sh --pins` on one machine. It updates the `system`,
`brew` and `dev` groups one at a time (or the groups you name), evaluates every
host, checks and builds after each, reverts a group that fails, and offers to
commit and push. Then run `./update.sh` on the other hosts.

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
- [tack v2.0.0 pin reference](https://github.com/manic-systems/tack/blob/v2.0.0/docs/pins-toml.md)
- [Nix cheat sheet](https://jdheyburn.co.uk/blog/nix-cheat-sheet)
