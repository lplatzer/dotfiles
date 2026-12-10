#!/usr/bin/env bash
# antidote (zsh plugin manager) — the project's recommended git clone, on every OS.
# ~/.zshrc sources it from ~/.antidote.
# Without git yet (a bare Debian/Ubuntu), install-tools installs git and clones it.
command -v git >/dev/null 2>&1 || { echo "antidote: no git yet; install-tools clones it" >&2; exit 0; }
[[ -d "$HOME/.antidote" ]] || git clone --depth=1 https://github.com/mattmc3/antidote.git "$HOME/.antidote"
