# AGENTS.md — AI agent instructions for lplatzer/dotfiles

This file tells AI coding agents how this repository works, what conventions to follow, and what not to break.

---

## What this repository is

Dotfiles managed by [chezmoi](https://chezmoi.io). chezmoi translates files in this source directory into files deployed to `$HOME` on target machines. The naming conventions and `.tmpl` suffix are load-bearing — they control where files land and how templates are rendered.

---

## chezmoi naming conventions

| Source name | Target location | Notes |
|---|---|---|
| `dot_foo` | `~/.foo` | The `dot_` prefix becomes `.` |
| `dot_config/bar` | `~/.config/bar` | Nested paths work the same way |
| `dot_foo.tmpl` | `~/.foo` | `.tmpl` stripped; file is rendered as Go template |
| `private_dot_foo` | `~/.foo` | Same as dot_, but chezmoi sets chmod 600 (700 for directories) |
| `private_Library/…` | `~/Library/…` | Any source directory that maps onto an existing macOS directory under `~/Library` takes `private_`, or chezmoi loosens it from 0700 to 0755 |
| `modify_foo` | `~/foo` | Merges into a file the app maintains. Without `.tmpl` and with `{{- /* chezmoi:modify-template */ -}}` on line 1 it is a template that reads the current file from `.chezmoi.stdin`; **without that marker chezmoi executes it as a script** |
| `symlink_foo` | `~/foo` | A symlink; the file content is the link target |
| `run_once_*.sh` | Not deployed | Executed on `chezmoi apply`; re-runs whenever its rendered content changes |
| `run_onchange_*` | Not deployed | Re-runs when its rendered content changes (embed a hash to track another file) |
| `Brewfile.tmpl` | `~/Brewfile` | No `dot_` prefix — deploys to `$HOME/Brewfile` directly |

**Never rename files** without understanding the chezmoi convention. A rename of `dot_zshrc.tmpl` to `zshrc.tmpl` would deploy `~/zshrc` instead of `~/.zshrc`, silently breaking the shell.

---

## Template variables

All template variables come from `.chezmoi.toml.tmpl`. The prompts run once per machine and are cached in `~/.config/chezmoi/chezmoi.toml`.

| Variable | Type | Used for |
|---|---|---|
| `.name` | string | Full name in `~/.gitconfig` |
| `.email` | string | Default git identity |
| `.work_email` | string | `~/.gitconfig-azure` identity |
| `.machine_type` | string | `"personal"` or `"work"` |
| `.is_personal` | bool | `machine_type == "personal"`; gates personal apps, signing, agent config |
| `.launcher` | string | `"alfred"` or `"spotlight"` (macOS): Alfred 6, its login item and Spotlight's Cmd+Space |
| `.docker_desktop` | bool | Docker Desktop (personal Macs, licensed work Macs); colima + docker CLI otherwise |
| `.password_manager` | string | `"1password"` (always on personal machines) or `"none"`: SSH agent, keys, signing |
| `.git_hosts` | list | `"github"`, `"azure-devops"`: SSH host blocks and the keys `scripts/ssh-keys.sh` creates |
| `.chezmoi.os` | builtin | `"darwin"` / `"linux"` / `"windows"` |
| `.chezmoi.arch` | builtin | `"amd64"` / `"arm64"` |
| `includeTemplate "distro" .` | partial | `darwin`, `windows`, `arch`, `debian` (Ubuntu and WSL too), `nixos` or `linux` |

A config written before a prompt existed lacks its key: read newer keys with `get . "key" | default …`, never `.key`, or the apply fails on such machines.

### Common template patterns

```
{{ if eq .chezmoi.os "darwin" }}...{{ end }}
{{ if ne .chezmoi.os "darwin" }}...{{ end }}
{{ if .is_personal }}...{{ end }}
{{ if and .is_personal (eq .chezmoi.os "darwin") }}...{{ end }}
{{ .name }}
{{ .email | quote }}
```

Always use `{{ ... }}` (no whitespace trimming) unless you understand when `{{- ... -}}` is needed. Malformed template syntax causes `chezmoi apply` to fail with a parse error.

---

## OS coverage

The install script (`run_once_install-tools.sh.tmpl`) handles two branches. When adding a tool, add it to both unless it is genuinely OS-specific:

- `Darwin` — CLIs and runtimes pinned in `dot_config/mise/config.toml.tmpl`; GUI apps from vendor installers in `run_once_install-vendor-apps.sh.tmpl`; Homebrew (`Brewfile.tmpl`, via `run_onchange_before_install-brew.sh.tmpl`) only for what has no vendor installer
- `pacman` (Arch/CachyOS) — `pacman -S` for packaged tools, AUR via `paru` for the rest

Windows has its own path: `run_onchange_before_install-windows-apps.ps1.tmpl` applies `.chezmoitemplates/windows/configuration.winget`. Other Linux distributions are not supported yet.

The `.chezmoiignore` file uses a template block to skip macOS-only source files on non-Darwin machines:

```
{{ if ne .chezmoi.os "darwin" }}
Brewfile
.aerospace.toml
{{ end }}
```

If you add a new macOS-only config file, add its basename to this block.

---

## Adding a new dotfile

1. Put the file in the source dir with the appropriate `dot_` prefix (and `.tmpl` suffix if it needs variables).
2. If the file contains secrets or should be `chmod 600`, use the `private_` prefix too.
3. If it is macOS-only, add it to the ignore block in `.chezmoiignore`.
4. Run `chezmoi diff` to verify the deployment target is correct before committing.

To add a file that already lives in `$HOME`:

```bash
chezmoi add ~/.config/somefile
```

To add it as a template (so you can inject variables):

```bash
chezmoi add --template ~/.config/somefile
```

---

## Brewfile changes

`Brewfile.tmpl` is deliberately tiny: the nvim preview libraries and AeroSpace, which have no vendor installer ([ADR 0003](docs/adr/0003-vendor-installers-over-homebrew-casks.md)). A new GUI app goes into `run_once_install-vendor-apps.sh.tmpl` instead, inside the `IS_PERSONAL` block if it is personal-only; a new CLI goes into the mise config.

---

## `run_once` scripts

Scripts named `run_once_*` execute on `chezmoi apply` when their content changes (chezmoi hashes the file). They are idempotent by design — every install step guards with `command -v` or existence checks before running. Do not break idempotency.

- `run_onchange_before_install-brew.sh.tmpl` — Homebrew and the Brewfile (macOS)
- `run_once_configure-macos.sh.tmpl` — macOS `defaults write` settings (Dock, menu bar, appearance, trackpad, hotkeys)
- `run_once_install-antidote.sh` — zsh plugin manager
- `run_once_install-tools.sh.tmpl` — mise, pinned CLIs, Claude Code, Codex, pnpm, Rex server (macOS, Arch, Debian/Ubuntu; nothing on NixOS)
- `run_once_install-vendor-apps.sh.tmpl` — macOS GUI apps, Rex, the font and the login items
- `run_onchange_before_install-windows-apps.ps1.tmpl` — winget configure and vendor apps (Windows)
- `run_install-rex.sh` — the Rex beta desktop client on Arch, asks for a download URL until it is installed
- `run_after_private-config.sh.tmpl` — personal machines: `~/.gitconfig.local` and `~/.ssh/config.local` from the 1Password item `dotfiles`, one try per machine

Because `run_once_` is keyed on the rendered hash, any edit re-runs the whole script on every machine. Steps that are genuinely once per machine go through the `once <id> -- <cmd>` helper.

The shell bootstrap sets `ErrorActionPreference = "Continue"` (PS) and omits `set -e` (bash) intentionally — optional installs failing should warn, not abort the entire setup session.

---

## What not to do

- Do not hardcode home directory paths as `/home/username/` or `/Users/username/` — use `$HOME` or chezmoi's `~` expansion.
- Do not install CLIs with `npm install -g` (and never `sudo npm`) — use the vendor's installer. Use `pnpm` for JS projects, Node 24 via mise.
- Do not add Python scripts — TypeScript, run directly by Node 24 (a `.ts` file, no build step), is the scripting language of choice.
- Do not add tools to only one OS branch without noting why it is intentionally omitted from the others.
- Do not add secrets, API keys, or credentials to any file — use the `private_dot_ssh/config.tmpl` pattern and route through 1Password where possible.
- Do not touch `Plans/` — it is excluded from deployment via `.chezmoiignore` and contains planning artifacts only.
- Do not put install commands or download links for closed betas in this public repo.

---

## Testing changes

```bash
# Preview what chezmoi would change (dry run)
chezmoi diff

# Apply and watch for errors
chezmoi apply -v

# Verify a specific file renders correctly
chezmoi cat ~/.zshrc

# Check template variable values chezmoi sees
chezmoi data
```

For the install scripts, test each OS branch in an appropriate VM or container before committing.

---

## Repo remote

```
git@github.com:lplatzer/dotfiles.git
```

New machines clone over HTTPS: `chezmoi init --apply lplatzer/dotfiles`.

