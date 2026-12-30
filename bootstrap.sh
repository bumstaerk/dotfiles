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

  step "Linked config (stow)"
  "$df" link

  step "Packages and asdf tools"
  "$df" install

  step "Syncthing (user service)"
  if systemctl --user is-enabled --quiet syncthing.service 2>/dev/null; then
    note "already enabled"
  else
    systemctl --user enable --now syncthing.service
  fi
  note "web UI: http://127.0.0.1:8384"

  step "Herdr desktop app"
  if [ -x "$HOME/.local/bin/herdr-app" ]; then
    note "already installed"
  else
    curl -fsSL https://releases.herdr.dev/app/install.sh | sh
  fi

  step "Synced config"
  "$df" push
  note "files that were replaced are kept as *.bak.<time>"

  step "herdr-nvim (Neovim inside the Herdr app)"
  if [ -x "$HOME/.config/herdr-app/mods/herdr-nvim/bin/herdr-nvim" ]; then
    note "already installed"
  else
    curl -fsSL https://raw.githubusercontent.com/ChmaraX/herdr-nvim/main/install.sh | sh -s -- --app ||
      note "not installed: open Herdr once, then re-run this script"
  fi

  step "Home Assistant widget (konradk/hass)"
  if [ -d "$HOME/.config/omarchy/plugins/hass" ]; then
    note "already installed"
  else
    omarchy plugin add https://github.com/konradk/hass.git --enable --yes
  fi
  omarchy bar put hass --after omarchy.tray >/dev/null && note "on the bar"

  step "Done. Left for you:"
  if ! gh auth status >/dev/null 2>&1; then
    echo "  - Sign in to GitHub: gh auth login"
  fi
  if omarchy-shell hass status 2>/dev/null | grep -q 'configured=false'; then
    echo "  - Home Assistant: run 'omarchy-shell hass settings' and paste the URL and a long-lived token (Profile → Security)"
  fi
  echo "  - Sign in to 1Password, and to anything else that needs an account"
  if [ ! -S "$HOME/.1password/agent.sock" ]; then
    echo "  - SSH keys from 1Password: Settings → Developer → Use the SSH Agent (~/.ssh/config picks it up)"
  fi
  if command -v tailscale >/dev/null && ! tailscale status >/dev/null 2>&1; then
    echo "  - Tailscale: sudo systemctl enable --now tailscaled && sudo tailscale up"
  fi
  echo "  - Syncthing: pair this machine with the others at http://127.0.0.1:8384"
  if lspci 2>/dev/null | grep -qi nvidia; then
    local hw=""
    for p in $(sed -n 's/^!\([a-z0-9-]*\).*/\1/p' "$dir/packages.txt" | grep -E 'nvidia|cuda'); do
      pacman -Q "$p" >/dev/null 2>&1 || hw+=" $p"
    done
    [ -n "$hw" ] && { echo "  - NVIDIA GPU found. If you want them: omarchy pkg add$hw"; }
  fi
  echo "  - Open a new terminal so the new ~/.bashrc takes effect"
  printf '%sRe-run this script any time to bring the machine up to date.%s\n' "$yellow" "$reset"
}

main "$@"
