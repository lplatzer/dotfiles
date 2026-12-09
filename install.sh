#!/usr/bin/env bash
# Fresh-machine bootstrap, one line:
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/lplatzer/dotfiles/main/install.sh)"
# (bash -c, not curl | bash: the prompts below need the terminal on stdin.)
#
# macOS: installs the Command Line Tools first (git, before chezmoi clones anything) and
# caches sudo for the whole apply, so the Homebrew installer and the .pkg installers don't
# stop half-way. Linux: straight to chezmoi. Then chezmoi asks its first-run questions and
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
fi

sh -c "$(curl -fsLS get.chezmoi.io)" -- -b "$HOME/.local/bin" init --apply lplatzer/dotfiles
status=$?

if [[ $status -eq 0 && "$(uname -s)" == "Darwin" ]]; then
  echo
  echo "Done. Next, the manual steps: ~/.local/share/chezmoi/scripts/wizard-mac.sh"
fi
exit $status
