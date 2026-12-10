#!/usr/bin/env bash
# Fresh-machine bootstrap, one line:
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/lplatzer/dotfiles/main/install.sh)"
# (bash -c, not curl | bash: the prompts below need the terminal on stdin.)
#
# macOS: installs the Command Line Tools first (git, before chezmoi clones anything) and
# caches sudo for the whole apply, so the Homebrew installer and the .pkg installers don't
# stop half-way. Linux: git from the package manager if it's missing (Debian/Ubuntu
# and Arch; on a bare Debian/Ubuntu install curl first: sudo apt-get install curl). Then chezmoi asks its first-run questions and
# applies. Afterwards, on a Mac: ~/.local/share/chezmoi/scripts/wizard-mac.sh
set -u

if [[ "$(uname -s)" == "Darwin" ]]; then
  if ! xcode-select -p >/dev/null 2>&1; then
    echo "Installing the Command Line Tools: confirm the dialog that opens."
    xcode-select --install 2>/dev/null || true
    until xcode-select -p >/dev/null 2>&1; do sleep 5; done
    echo "Command Line Tools installed."
  fi

  echo "Your password, once: the apply installs Homebrew and a few .pkg apps."
  sudo -v || { echo "sudo is needed for the first apply." >&2; exit 1; }
  # Keep the sudo timestamp fresh until this script ends (the apply can take a while).
  while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done 2>/dev/null &
  SUDO_KEEPALIVE=$!
  trap 'kill "$SUDO_KEEPALIVE" 2>/dev/null' EXIT
elif ! command -v git >/dev/null 2>&1; then
  echo "Installing git (your password, once)."
  if command -v apt-get >/dev/null 2>&1; then
    sudo apt-get update && sudo apt-get install -y git
  elif command -v pacman >/dev/null 2>&1; then
    sudo pacman -S --noconfirm --needed git
  fi
  command -v git >/dev/null 2>&1 || { echo "Install git, then run this again." >&2; exit 1; }
fi

sh -c "$(curl -fsLS get.chezmoi.io)" -- -b "$HOME/.local/bin" init --apply lplatzer/dotfiles
status=$?

if [[ $status -eq 0 && "$(uname -s)" == "Darwin" ]]; then
  echo
  echo "Done. Next, the manual steps: ~/.local/share/chezmoi/scripts/wizard-mac.sh"
elif [[ $status -eq 0 ]]; then
  echo
  echo "Done. Log in again for zsh; for git over SSH: ~/.local/share/chezmoi/scripts/ssh-keys.sh"
fi
exit $status
