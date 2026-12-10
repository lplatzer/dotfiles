#!/bin/bash
# SSH keys for the git hosts picked at `chezmoi init` (git_hosts), macOS and Linux.
# The Mac wizard runs it; elsewhere run it by hand after the first apply:
#   ~/.local/share/chezmoi/scripts/ssh-keys.sh
#
#   personal machines   the keys are already in 1Password: nothing to create
#   work, 1Password     an RSA-4096 key per host, created in 1Password; its public half
#                       goes to ~/.ssh/<host>.pub so ssh offers the right agent key
#   work, no manager    key files with a passphrase: ECDSA P-384 for GitHub,
#                       RSA-4096 for Azure DevOps (it accepts nothing else)
#
# 1Password can't store ECDSA keys, hence RSA there; no Ed25519 by choice. Safe to re-run:
# a host whose ~/.ssh/<host>.pub exists is left alone.
set -u

warn() { printf '  ⚠ %s\n' "$*" >&2; }
open_url() { { command -v open >/dev/null && open "$1"; } || { command -v xdg-open >/dev/null && xdg-open "$1"; } || echo "  visit $1"; } 2>/dev/null

DATA=$(chezmoi data --format json) || { warn "chezmoi data failed: run chezmoi init first"; exit 1; }
PERSONAL=$(jq -r '.is_personal' <<<"$DATA")
PM=$(jq -r '.password_manager // "1password"' <<<"$DATA")
HOSTS=$(jq -r '(.git_hosts // ["github"])[]' <<<"$DATA")
HOSTNAME_SHORT=$(hostname -s)

if [[ "$PERSONAL" == "true" ]]; then
  echo "  Personal machine: the SSH keys are in your 1Password vault. Nothing to create."
  exit 0
fi

mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
CREATED=()

for host in $HOSTS; do
  pub="$HOME/.ssh/$host.pub"
  case "$host" in
    github)       label="GitHub" ;;
    azure-devops) label="Azure DevOps" ;;
    *)            warn "unknown git host $host"; continue ;;
  esac
  if [[ -e "$pub" ]]; then echo "  $label: key exists ($pub)"; continue; fi

  if [[ "$PM" == "1password" ]]; then
    if ! op whoami >/dev/null 2>&1; then
      warn "$label: the 1Password CLI can't reach the app (Settings → Developer → Integrate with 1Password CLI)"
      continue
    fi
    title="$label SSH key ($HOSTNAME_SHORT)"
    key=$(op item create --category "SSH Key" --title "$title" --ssh-generate-key rsa4096 --format json \
      | jq -r '.fields[] | select(.id == "public_key" or .label == "public key") | .value' | head -n1)
    if [[ "$key" != ssh-rsa* ]]; then warn "$label: 1Password didn't return a public key"; continue; fi
    printf '%s %s\n' "$key" "$title" > "$pub"
    echo "  $label: created \"$title\" in 1Password"
  else
    if [[ "$host" == "github" ]]; then type=(-t ecdsa -b 384); else type=(-t rsa -b 4096); fi
    echo "  $label: choose a passphrase for the new key (the agent remembers it after first use)."
    ssh-keygen "${type[@]}" -C "$label ($HOSTNAME_SHORT)" -f "$HOME/.ssh/$host" </dev/tty || { warn "$label: ssh-keygen failed"; continue; }
    if [[ "$(uname -s)" == "Darwin" ]]; then ssh-add --apple-use-keychain "$HOME/.ssh/$host" </dev/tty; fi
  fi
  CREATED+=("$host")
done

for host in ${CREATED[@]+"${CREATED[@]}"}; do
  pub="$HOME/.ssh/$host.pub"
  echo
  if [[ "$host" == "github" ]]; then
    echo "  Add this key to GitHub as an Authentication key$([[ "$PM" == "1password" ]] && echo ", and again as a Signing key"):"
  else
    echo "  Add this key in Azure DevOps: User settings (top right) → SSH public keys → New key:"
  fi
  cat "$pub"
  command -v pbcopy >/dev/null && pbcopy <"$pub" && echo "  (copied to the clipboard)"
  [[ "$host" == "github" ]] && open_url "https://github.com/settings/ssh/new"
  [[ "$host" == "azure-devops" ]] && open_url "https://dev.azure.com"
  read -r -p "  Added? Press Enter to continue " _ </dev/tty || true
done

if [[ "$PM" == "1password" && " ${CREATED[*]-} " == *" github "* ]]; then
  echo "  Run chezmoi apply once more: it turns on commit signing with the new GitHub key."
fi
exit 0
