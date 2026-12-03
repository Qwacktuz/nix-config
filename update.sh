#!/usr/bin/env bash
# One updater for every host, Darwin or NixOS.
#
#   ./update.sh                    pull, format, check and switch this host
#   ./update.sh --pins [GROUP...]  also update tack pins first (default groups:
#                                  system brew dev), then commit them
#   ./update.sh --no-pull          skip `git pull`
#
# Update pins on one machine with --pins and push; on every other host, a plain
# ./update.sh pulls and switches to them. See docs/tack.md.

set -euo pipefail

usage() {
  sed -n '2,10s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"
}

pull=true
pins=false
groups=()
while (($#)); do
  case "$1" in
  --pins) pins=true ;;
  --no-pull) pull=false ;;
  -h | --help)
    usage
    exit 0
    ;;
  -*)
    echo "Unknown option: $1" >&2
    usage >&2
    exit 1
    ;;
  *)
    if ! $pins; then
      echo "Groups are only valid after --pins: $1" >&2
      exit 1
    fi
    groups+=("$1")
    ;;
  esac
  shift
done
if $pins && ((${#groups[@]} == 0)); then
  groups=(system brew dev)
fi

# Run from the flake root, wherever the repo is cloned.
cd "$(dirname "${BASH_SOURCE[0]}")"

case "$(uname -s)" in
Darwin) platform=darwin ;;
Linux) platform=os ;;
*)
  echo "Unsupported OS: $(uname -s)" >&2
  exit 1
  ;;
esac
host=$(hostname -s)

ask() {
  local answer
  read -rp "$1 (y/n): " answer
  [[ $answer =~ ^[Yy]$ ]]
}

# -- Sync the checkout --------------------------------------------------------

if $pull; then
  if ! git symbolic-ref -q HEAD >/dev/null; then
    echo "Not on a branch (detached HEAD); skipping git pull."
  elif ! git rev-parse -q --verify '@{upstream}' >/dev/null; then
    echo "Branch has no upstream; skipping git pull."
  else
    echo "Pulling $(git rev-parse --abbrev-ref '@{upstream}')..."
    if ! git pull --ff-only; then
      echo "git pull failed. Resolve it, or rerun with --no-pull." >&2
      exit 1
    fi
  fi
fi

# Patched pins must be in the store before the flake can evaluate. Does
# nothing when no pins are patched.
if [[ -d .tack/patches ]]; then
  echo "Building patched pins..."
  nix-build .tack -A _patched -o .tack/patched
fi

# -- Update pins --------------------------------------------------------------

# Evaluate every host without building it, as CI does. Catches a pin update
# that only breaks another machine.
eval_all_hosts() {
  local kind name failed=0
  for kind in darwinConfigurations nixosConfigurations; do
    for name in $(nix eval --raw ".#$kind" --apply 'h: toString (builtins.attrNames h)'); do
      echo "  $kind.$name"
      if ! nix eval --raw --option allow-import-from-derivation false \
        ".#$kind.$name.config.system.build.toplevel.drvPath" >/dev/null; then
        echo "  $kind.$name failed to evaluate" >&2
        failed=1
      fi
    done
  done
  return "$failed"
}

if $pins; then
  if [[ -n $(git status --porcelain -- .tack) ]]; then
    echo "Uncommitted changes in .tack; commit or revert them before --pins." >&2
    exit 1
  fi

  # Use the dev shell's tack if it is active; otherwise build the same pinned
  # release directly.
  if command -v tack &>/dev/null; then
    tack=tack
  else
    echo "Building tack..."
    # shellcheck disable=SC2016 # Nix interpolates ${inputs.tack}, not the shell.
    tack="$(nix-build --no-out-link -E '
      let
        inputs = import ./.tack;
        pkgs = import inputs.nixpkgs { };
      in
      pkgs.callPackage "${inputs.tack}/nix/package.nix" { }
    ')/bin/tack"
  fi

  updated=()
  for group in "${groups[@]}"; do
    echo "Updating pins: $group..."
    "$tack" update "$group"

    # Successful groups are staged, so this shows only this group's changes.
    if git diff --quiet -- .tack && [[ -z $(git ls-files --others --exclude-standard -- .tack) ]]; then
      echo "No changes in $group."
      continue
    fi

    # Cheapest first: evaluating every host takes seconds and catches most
    # breakage; building this host takes minutes.
    echo "Checking $group..."
    if eval_all_hosts && nix flake check && nh "$platform" build .; then
      updated+=("$group")
      # Stage, so the next group's diff shows only its own changes.
      git add -- .tack
    else
      echo "Update of $group failed; reverting it." >&2
      "$tack" undo || true
      git checkout -- .tack
      git clean -fdq -- .tack
    fi
  done

  if ((${#updated[@]})); then
    if [[ $platform == darwin ]] && [[ " ${updated[*]} " == *" brew "* ]]; then
      echo "Checking Homebrew casks for $host..."
      # Use Nix's Python: macOS may only have the Xcode placeholder.
      nix shell nixpkgs#python3 -c python3 scripts/check-brew-casks.py "$host" ||
        echo "The cask check failed; see above." >&2
    fi

    git diff --cached --stat -- .tack
    message="chore: update ${updated[*]} pins"
    if ask "Commit \"$message\"?"; then
      git commit -m "$message" -- .tack
      if git rev-parse -q --verify '@{upstream}' >/dev/null && ask "Push?"; then
        git push
      fi
    else
      echo "Leaving the pin updates staged and uncommitted."
    fi
  else
    echo "No pins were updated."
  fi
fi

# -- Switch -------------------------------------------------------------------

echo "Formatting..."
nix fmt

echo "Checking flake..."
nix flake check

# nh picks the configuration matching this machine's hostname.
echo "Switching $host..."
nh "$platform" switch .

# Activation never upgrades Homebrew packages, so offer it separately. Versions
# come from the pinned taps. Don't add --greedy: it compares install receipts
# rather than app bundles and can downgrade apps that updated themselves.
if [[ $platform == darwin ]] && command -v brew &>/dev/null; then
  outdated=$(brew outdated --quiet)
  if [[ -n $outdated ]]; then
    brew upgrade --dry-run
    if ask "Upgrade Homebrew packages?"; then
      brew upgrade || echo "Some Homebrew upgrades failed; see above." >&2
    else
      echo "Skipping Homebrew upgrades."
    fi
  else
    echo "Homebrew packages are up to date with the pinned taps."
  fi
fi

# A Spotify update, from Homebrew or Spotify's own updater, replaces the app
# and drops Spicetify's patch. Reapply when Spotify is unpatched or newer than
# the version Spicetify last backed up. On NixOS, spicetify-nix patches Spotify
# during the build, so switching is enough.
if [[ $platform == darwin ]] && command -v spicetify-apply &>/dev/null; then
  spotify=/Applications/Spotify.app
  if [[ -d $spotify ]]; then
    version=$(defaults read "$spotify/Contents/Info" CFBundleShortVersionString 2>/dev/null || true)
    backed_up=$(sed -n '/^\[Backup\]/,/^\[/s/^version *= *//p' "${XDG_CONFIG_HOME:-$HOME/.config}/spicetify/config-xpui.ini" 2>/dev/null || true)
    if [[ ! -f $spotify/Contents/Resources/Apps/xpui/spicetify-config.json ]] ||
      [[ -n $version && $backed_up != "$version"* ]]; then
      echo "Reapplying Spicetify to Spotify ${version:-(unknown version)}..."
      spicetify-apply || echo "spicetify-apply failed; see above." >&2
    else
      echo "Spicetify is applied to Spotify $version."
    fi
  fi
fi

if ask "Collect garbage?"; then
  echo "Collecting garbage..."
  nh clean all
  nix store optimise

  if [[ $platform == darwin ]] && command -v mo &>/dev/null; then
    echo "Running Mole cleanup..."
    mo clean
    mo optimize
  fi
else
  echo "Skipping garbage collection."
fi
