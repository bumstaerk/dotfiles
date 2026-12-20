#!/bin/bash
# Set up (or bring up to date) an Omarchy machine from this repo.
#
#   curl -fsSL https://raw.githubusercontent.com/bumstaerk/dotfiles/main/bootstrap.sh | bash
#   # or, from a clone:
#   ~/dotfiles/bootstrap.sh
#
# Safe to re-run: every step skips what is already done. Run it in a terminal,
# because package installs ask for your password.
#
# Environment:
#   DOTFILES_DIR   where the repo lives (default ~/dotfiles)
#   DOTFILES_REPO  clone URL (default the public GitHub repo over HTTPS)
#   BOOTSTRAP_ONLY=clone   stop after cloning/updating the repo

# Everything is inside main, called on the last line, so a partial download
# piped into bash runs nothing.
main() {
  set -euo pipefail
  local dir=${DOTFILES_DIR:-$HOME/dotfiles}
  local repo=${DOTFILES_REPO:-https://github.com/bumstaerk/dotfiles.git}
  local bold=$'\e[1m' dim=$'\e[2m' yellow=$'\e[33m' reset=$'\e[0m'
  step() { printf '\n%s==> %s%s\n' "$bold" "$*" "$reset"; }
  note() { printf '%s    %s%s\n' "$dim" "$*" "$reset"; }

  command -v omarchy >/dev/null || { echo "This is meant for an Omarchy machine (no 'omarchy' command found)." >&2; exit 1; }

  step "Tools the dotfiles script needs (git, stow, rsync)"
  omarchy pkg add git stow rsync

  step "Dotfiles repo in $dir"
  if [ -d "$dir/.git" ]; then
    if [ -n "$(git -C "$dir" status --porcelain)" ]; then
      note "has local changes: not pulling (commit or stash them, then re-run)"
    else
      git -C "$dir" pull --ff-only
    fi
  else
    git clone "$repo" "$dir"
  fi
  [ "${BOOTSTRAP_ONLY:-}" = clone ] && { note "BOOTSTRAP_ONLY=clone: stopping here"; return 0; }

  local df="$dir/bin/dotfiles"

  step "Linked config (stow): plugins, ha-logbar, ~/.tool-versions"
  "$df" link

  step "Packages from packages.txt, then asdf tools from ~/.tool-versions"
  "$df" install

  step "Synced config: Omarchy, Hyprland, .bashrc, mise"
  "$df" push
  note "files that were replaced are kept as *.bak.<time>"

  step "Home Assistant log widget"
  omarchy bar put bumstaerk.ha-logs --after omarchy.tray >/dev/null && note "on the bar"
  local hacfg="$HOME/.config/ha-logbar/config.json"
  if [ ! -f "$hacfg" ]; then
    mkdir -p "$(dirname "$hacfg")"
    install -m 600 "$dir/linked/ha-logbar/code/ha-logbar/config.example.json" "$hacfg"
    note "created $hacfg from the example (mode 600)"
  fi

  step "Done. Left for you:"
  if ! gh auth status >/dev/null 2>&1; then
    echo "  - Sign in to GitHub: gh auth login"
  fi
  if grep -q PASTE_LONG_LIVED_ACCESS_TOKEN_HERE "$hacfg" 2>/dev/null; then
    echo "  - Home Assistant: put the real URL and a long-lived token (Profile → Security) in $hacfg"
  fi
  echo "  - Sign in to 1Password, and to anything else that needs an account"
  if lspci 2>/dev/null | grep -qi nvidia; then
    local hw=""
    for p in $(sed -n 's/^!\([a-z0-9-]*\).*/\1/p' "$dir/packages.txt" | grep -E 'nvidia|cuda'); do
      pacman -Q "$p" >/dev/null 2>&1 || hw+=" $p"
    done
    [ -n "$hw" ] && { echo "  - NVIDIA GPU found. If you want them: omarchy pkg add$hw"; }
  fi
  echo "  - Open a new terminal so the new ~/.bashrc (asdf, pnpm) takes effect"
  printf '%sRe-run this script any time to bring the machine up to date.%s\n' "$yellow" "$reset"
}

main "$@"
