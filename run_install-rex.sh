#!/usr/bin/env bash
# Rex desktop client on Linux (the terminal on Hyper+Enter). The Rex *server* is public and
# comes from run_once_install-tools (Rex's package repository); the Linux *client* is still a
# beta, so its download link stays out of this public repo and this script asks for it.
# Runs on every apply (no run_once) but exits at once when the client is installed, so it
# only asks until then; Enter skips until the next apply.
# The client lives in ~/.local/opt/rex-app, linked as ~/.local/bin/rex-app, which is what
# Hyprland's mod+Return runs. `rex` on PATH stays the server package's CLI.
# Handles a single binary or AppImage (AppImages also need fuse2) and a tarball; anything
# else gets a message to install it by hand.

[[ "$(uname -s)" == "Linux" ]] || exit 0
# Desktop client only where there is a desktop (Hyprland on Arch), not in WSL or on servers.
command -v pacman >/dev/null 2>&1 || exit 0
grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null && exit 0

APP_DIR="$HOME/.local/opt/rex-app"
LINK="$HOME/.local/bin/rex-app"
mkdir -p "$HOME/.local/bin"

# Earlier versions put the client at ~/.local/bin/rex, where the server package's CLI now
# belongs: move it over once.
if [[ ! -e "$LINK" && -f "$HOME/.local/bin/rex" && ! -L "$HOME/.local/bin/rex" ]]; then
  mkdir -p "$APP_DIR" && mv "$HOME/.local/bin/rex" "$APP_DIR/rex" && ln -sf "$APP_DIR/rex" "$LINK"
fi
[[ -x "$LINK" ]] && exit 0

REX_URL=""
read -r -p "Rex for Linux client (beta) download URL — Enter skips: " REX_URL < /dev/tty 2>/dev/null || true
if [[ -z "$REX_URL" ]]; then
  echo "Rex client not installed: Hyper+Enter needs ~/.local/bin/rex-app. The next chezmoi apply asks again." >&2
  exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL "$REX_URL" -o "$tmp/rex.download" || { echo "Rex download failed. Rerun chezmoi apply." >&2; exit 0; }

kind=$(file -b "$tmp/rex.download")
case "$kind" in
  *ELF*)   # a single binary or an AppImage
    mkdir -p "$APP_DIR" && install -m 755 "$tmp/rex.download" "$APP_DIR/rex" && ln -sf "$APP_DIR/rex" "$LINK" ;;
  *gzip*|*XZ*|*Zstandard*|*bzip2*|*tar\ archive*)
    rm -rf "$APP_DIR" && mkdir -p "$APP_DIR" && tar -xf "$tmp/rex.download" -C "$APP_DIR"
    bin=$(find "$APP_DIR" -type f -perm -u+x -iname 'rex*' | head -1)
    if [[ -n "$bin" ]]; then
      ln -sf "$bin" "$LINK"
    else
      echo "Rex: unpacked to $APP_DIR, but no 'rex' executable in it. Link it to $LINK by hand." >&2
    fi ;;
  *)
    echo "Rex: unexpected download ($kind). Install it by hand so $LINK runs it." >&2 ;;
esac
[[ -x "$LINK" ]] && echo "Rex client installed: $LINK"
exit 0
