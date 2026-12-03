# Pinning inputs with tack

[tack](https://github.com/manic-systems/tack) pins every input except
`devenv-root`. Nix still evaluates and builds the configuration. See the
[v2.0.0 pin reference](https://github.com/manic-systems/tack/blob/v2.0.0/docs/pins-toml.md)
for every option.

## How it fits together

| File | Purpose | Edit by hand? |
| --- | --- | --- |
| `.tack/pins.toml` | Inputs, groups, follows, freezes, and patches | Yes |
| `.tack/pins.lock.json` | Exact revisions and hashes | No |
| `.tack/default.nix` | Resolver that turns the lock into inputs | No; excluded from treefmt |
| `.tack/patches/` | Patches applied to pins | Local patches only |
| `.tack/diffs/` | Generated diffs of patched pins | No |
| `flake.nix` | Imports `.tack` and passes the pins to flake-parts | Yes |
| `flake.lock` | Locks only `devenv-root` | No |

`devenv-root` is a native input because `.envrc` replaces it with
`--override-input`, which cannot replace tack pins. `nix flake update` does not
update them either.

In modules, use `inputs.NAME`. `self.inputs` and flake-parts' `inputs'` contain
only native flake inputs. Commit everything under `.tack` that Git does not
ignore: the flake cannot see untracked files.

The dev shell provides the tack CLI, built from the pinned `tack` release.
Unless a pin is [patched](#patches), builds do not need the CLI.

## Pins and groups

All pins are in use. These groups can be updated separately:

| Group | Pins | Why they move together |
| --- | --- | --- |
| `system` | `nixpkgs`, `nix-darwin`, `home-manager`, `sops-nix`, `apple-silicon`, `stylix`, `spicetify-nix`, `nix-jetbrains-plugins` | Stylix sets Home Manager options; JetBrains plugin data must match the IDE versions in nixpkgs |
| `brew` | `nix-homebrew`, `homebrew-core`, `homebrew-cask` | Homebrew must be able to read the pinned taps |
| `dev` | `flake-parts`, `import-tree`, `systems`, `devenv`, `treefmt-nix`, `tack` | Flake plumbing and the dev shell |

Groups do not detect dependencies. If two pins must match, put them in the same
group. Only Cholla evaluates `nix-jetbrains-plugins` and `apple-silicon`. Only
the Macs evaluate `stylix` and `spicetify-nix`.

`[all_follow]` applies to matching inputs at any depth. For example, every
input named `nixpkgs` or `nixpkgs-lib` uses our `nixpkgs`. To let one pin keep
its own copy, set `exclude_follow = ["nixpkgs"]` on it.

## Update

Start with a clean `.tack` directory and update one group at a time:

```sh
tack look                 # show available updates; changes nothing
tack update brew          # a group, a pin, or everything if omitted
git diff .tack
nix flake check
nh darwin build .         # on Linux: nh os build .
```

`nix flake check` does not build hosts and can pass when a host is broken, so
always build too. After a `brew` update, run the cask checker on a Mac with that
Mac's hostname:

```sh
python3 scripts/check-brew-casks.py luna
```

After a `system` update, evaluate the other hosts as CI does. For example:

```sh
nix eval --raw --option allow-import-from-derivation false \
  .#nixosConfigurations.cholla.config.system.build.toplevel.drvPath
```

Use `darwinConfigurations` for Macs. Then commit and switch:

```sh
git add .tack
git commit -m "chore: update brew pins"
./update.sh               # pulls, formats, checks, and switches
```

`./update.sh --pins [GROUP...]` automates this section: it updates each group
(default `system brew dev`), evaluates every host, runs `nix flake check`,
builds this host, and undoes a group that fails. On a Mac it runs the cask
checker after a `brew` update. It then offers to commit and push, and switches.
Other hosts pick the pins up with a plain `./update.sh`.

### Undo an update

Before committing, `tack undo` reverts the last tack change and `tack redo`
reapplies it. This history is local to the machine and checkout. After
committing, use `git revert COMMIT`. If the update is already active, switch
again after reverting it.

## Freeze

```sh
tack freeze nixpkgs       # skip it in group and full updates
tack unfreeze nixpkgs
```

`freeze` also accepts groups. **Naming a frozen pin still updates it**: `tack
update nixpkgs` moves it and freezes the new revision. To skip a pin once, use
`tack update system --exclude nixpkgs`.

A nixpkgs update can bring a JetBrains IDE version before
`nix-jetbrains-plugins` has every plugin for it. Cholla then skips the missing
plugins with an evaluation warning (`jetbrains: no idea … build of …`) instead
of failing, so `nixpkgs` does not need freezing. The plugins return once they
are published. As of 2026-12-03, IDEA 2026.3 lacks `com.jetbrains.rust` and
`org.jetbrains.android`.

## Add or remove a pin

```sh
tack add NAME github:OWNER/REPO
tack add NAME github:OWNER/REPO --fetch                    # source only
tack add NAME github:OWNER/REPO --fetch --tag 'v{version}' # release tags
tack rm NAME
```

To group a new pin, rename its table to `[inputs.GROUP.NAME]` in `pins.toml`,
then run `tack update NAME`. Remove every use of a pin before removing the pin.
Use `tack tree` to see pins and what they follow, and `tack dedup` to find
duplicate inputs.

## Patches

Patch a flake or source-only pin with a pull request, commit, patch URL, or
local file. Paths to local files are relative to `.tack`:

```sh
tack patch add nixpkgs https://github.com/NixOS/nixpkgs/pull/NUMBER
tack patch add nixpkgs patches/nixpkgs/fix.patch
git add .tack             # required before Nix can see the patch
```

Review patches before using them. tack saves remote patches in the repository,
so later changes to a pull request are not picked up automatically. Use `tack
patch update NAME` to download them again and `tack patch rm NAME SOURCE` to
remove one. Once a pull request is merged, `tack update` drops its patch when
the updated pin includes it. Test and commit each change. Patching nixpkgs can
cause more local builds because patched packages may not be in the binary cache.

### Patched pins on other machines

**Every machine needs the patched source in its Nix store before it can
evaluate the flake.** Otherwise, hosts, checks, and even the dev shell fail with
`the patched tree of 'NAME' is not in the store`. After pulling a patch, run
this from the repository root. It does not need the dev shell or tack CLI:

```sh
nix-build .tack -A _patched -o .tack/patched
```

The ignored `.tack/patched*` links keep the source from being garbage-collected.
If the dev shell already works, `tack materialize` does the same job. Repeat
this when a patch or patched pin changes, or if the source is missing.

CI runs the same command before its checks.

## Update tack

```sh
tack update tack
direnv reload
tack init --resolver      # update .tack/default.nix to match the CLI
```

Review the release notes and resolver diff. Then check, build, and commit. Do
not run `tack init --force`: it overwrites `pins.toml`.

The CLI has its own pin because the pinned nixpkgs has tack 1.x, which lacks
groups and freeze. As of 2026-11-29, nixpkgs-unstable has 2.0.0. Once the pinned
nixpkgs has 2.0.0 or later:

1. Replace the `callPackage` line in `modules/flake/devshells.nix` with `tack`.
2. Reload the dev shell and run `tack init --resolver`.
3. Run `tack rm tack`, then check, build, and commit.

## GitHub rate limit

Without a token, GitHub allows 60 API requests per hour. Nix and tack use a
read-only token from SOPS to raise this limit. See
[setup, rotation, and host requirements](secrets.md#github-token).

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `FAILED: auth` or `[✗] … auth:` | Check the [GitHub token](secrets.md#github-token), or wait for the limit to reset |
| `patched tree … is not in the store` | [Build the patched source](#patched-pins-on-other-machines) |
| `patch … is missing` | Run `git add .tack` |
| `patches … changed since the lock was written` | Run `tack update NAME`; this can also update the pin, so review the diff |
| tack says the resolver is out of date | Reload the dev shell, then run `tack init --resolver` |
| An option or module was removed after a partial update | Update the related pins together and keep them in one group |
| A pin is missing from `self.inputs` or `inputs'` | Use `inputs.NAME` |
| `nix flake update` does not move a pin | Use `tack update NAME` |
