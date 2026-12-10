# dotfiles

Dotfiles and machine setup managed by [chezmoi](https://chezmoi.io), for macOS (primary), Windows and Linux. The decisions behind the setup are in [`docs/adr/`](docs/adr/).

---

## What you get

| Category | Tools |
|---|---|
| **Shell** | zsh + [antidote](https://getantidote.github.io), [starship](https://starship.rs) (Catppuccin Mocha), eza, zoxide, fzf (Ctrl+R for history), fd, ripgrep, jq, yazi, 7-Zip |
| **Editor** | [Neovim](https://neovim.io) with LazyVim, cloned from [`lplatzer/nvim`](https://github.com/lplatzer/nvim) into `~/.config/nvim` |
| **Git** | git, gh, lazygit with delta, git-lfs, git-filter-repo; per-host identities and SSH keys for GitHub and Azure DevOps |
| **Runtimes** | [mise](https://mise.jdx.dev), pinned in `~/.config/mise/config.toml`: Node 24, Python + uv; Rust, Go and Zig on personal machines, .NET on work machines |
| **Infra** | OpenTofu, Ansible, nushell, htop, GNU make; containers through Docker Desktop or colima (see below) |
| **JS** | [pnpm](https://pnpm.io), from its own installer |
| **AI CLIs** | [Claude Code](https://claude.com/claude-code) and [Codex](https://github.com/openai/codex), from their vendors' installers |
| **Terminal** | [Rex](https://www.superlogical.com/rex): the app on macOS (stable channel on work Macs, preview on personal ones); the Rex server on Linux and Windows. The Windows (alpha) and Linux (beta) desktop clients ask for a download link, because there is no public one yet |
| **Windows/tiling** | AeroSpace (macOS), GlazeWM (Windows), Hyprland (Linux), all on the same Hyper-key bindings ([cheatsheet](TILING-CHEATSHEET.md)) |
| **Font** | 0xProto Nerd Font |

GUI apps come from each vendor's own installer, not Homebrew casks ([ADR 0003](docs/adr/0003-vendor-installers-over-homebrew-casks.md)). Work and personal machines get different sets ([ADR 0004](docs/adr/0004-work-and-personal-machine-boundary.md)); see [Personal vs. work machines](#personal-vs-work-machines).

---

## Quick start

### macOS and Linux

One line on a fresh machine:

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/lplatzer/dotfiles/main/install.sh)"
```

[`install.sh`](install.sh) gets the prerequisites first. On macOS that is the Command Line Tools (git) and your password, cached for the whole apply, because Homebrew and a few `.pkg` apps need it. On Linux it is git from apt or pacman (on a bare Debian or Ubuntu, `sudo apt-get install curl` first). Then it installs chezmoi to `~/.local/bin` and runs `chezmoi init --apply lplatzer/dotfiles`.

chezmoi asks its questions on the first run and caches the answers in `~/.config/chezmoi/chezmoi.toml` (`chezmoi init` asks again for new ones; `chezmoi edit-config` changes an answer):

| Prompt | Asked on | Used for |
|---|---|---|
| `What type of machine is this` (`personal` / `work`) | all | Which apps, toolchains, signing and agent config the machine gets |
| `Launcher on Cmd+Space` (`alfred` / `spotlight`) | macOS | Alfred 6 needs a Powerpack licence; with Spotlight, Alfred isn't installed |
| `Docker Desktop licence for this work Mac` | work Macs | Docker Desktop, or colima with the docker CLI |
| `Password manager for SSH keys` (`1password` / `none`) | work machines | 1Password's SSH agent, or key files with a passphrase. Personal machines always use 1Password |
| `Git hosts on this machine` (`github`, `azure-devops`) | all | SSH host config and the keys to create |
| `Full name`, `Personal email`, `Work email` | all | git identities |

**macOS** needs macOS 15 or later and Apple Silicon for Rex; the rest runs on 13+. The apply runs these scripts, in order:

1. `run_onchange_before_install-brew.sh.tmpl`: Homebrew, then the slim Brewfile (the nvim preview libraries, AeroSpace, htop, GNU make). Re-runs only when the Brewfile changes.
2. `run_once_configure-macos.sh.tmpl`: Finder, Dock, menu bar, appearance, trackpad and keyboard-shortcut defaults.
3. `run_once_install-antidote.sh`: the zsh plugin manager.
4. `run_once_install-tools.sh.tmpl`: mise and the pinned CLIs and runtimes, then Claude Code, Codex and pnpm from their vendors.
5. `run_once_install-vendor-apps.sh.tmpl`: Rex, browsers, Claude and ChatGPT desktop, VS Code and the rest of the app list, the font, then the login items. Personal Macs get the personal block too.
6. `run_after_private-config.sh.tmpl`: on personal machines, the private values from 1Password (see [Private values](#private-values)).

Some apps install from a `.pkg` and ask for your password (Logi Options+, and Tailscale on personal Macs). If one fails, run `chezmoi apply` again.

**Linux** depends on the distribution:

- **Arch and CachyOS:** the system, the Hyprland desktop and the CLI stack from pacman, AUR packages through `paru` if it's there, then mise, the vendor CLIs and the Rex server. Personal machines add the 1Password CLI, Tailscale and the messaging apps. The Rex desktop client is in beta on Linux: each apply asks for its download link until `~/.local/bin/rex-app` exists (Enter skips).
- **Debian and Ubuntu, WSL included:** a shell and CLI setup without a desktop. The build and media prerequisites come from apt, then the same pinned mise stack as the Macs, the vendor CLIs and the Rex server.
- **NixOS:** the dotfiles only; packages come from the Nix configuration.
- Other distributions get the config files but no tools.

### Windows### Windows

The wizard checks the execution policy, winget and OpenSSH, runs the apply, then sets up the SSH agent and keys, the Claude WSL policy and Rex:

```powershell
irm https://raw.githubusercontent.com/lplatzer/dotfiles/main/scripts/wizard-windows.ps1 -OutFile wizard-windows.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\wizard-windows.ps1
```

Or by hand:

```powershell
winget install twpayne.chezmoi
chezmoi init --apply lplatzer/dotfiles
```

The apply runs `winget configure` on `.chezmoitemplates/windows/configuration.winget` (one UAC prompt). It also installs superwhisper and Keymapp from their vendors, adds the 0xProto Nerd Font for the current user, and merges the Windows Terminal settings into the file Terminal keeps. zsh, mise and the Unix scripts stay off the Windows host, because dev tooling lives in WSL ([ADR 0002](docs/adr/0002-code-lives-inside-the-dev-environment.md)).

### After the first apply: the wizard

Sign-ins, licences, system extensions and privacy permissions can't be scripted. The wizard walks through them one stage at a time and skips what's already done:

```bash
~/.local/share/chezmoi/scripts/wizard-mac.sh       # macOS
~/.local/share/chezmoi/scripts/ssh-keys.sh         # Linux: the SSH keys for git
```

On Windows, `scripts/wizard-windows.ps1` (see above) covers the PC.

### SSH keys and signing

Personal machines keep their keys in 1Password, and its SSH agent serves them; commits are signed with the personal key. On work machines, `scripts/ssh-keys.sh` (a wizard stage on macOS and Windows) creates a key for each git host you picked, then opens the page where you add it:

- **With 1Password:** an RSA-4096 key per host, created in 1Password. Its public half goes to `~/.ssh/<host>.pub` so ssh offers the right key. Commits are signed with the GitHub key from the next apply on.
- **Without:** key files with a passphrase, ECDSA P-384 for GitHub and RSA-4096 for Azure DevOps (it accepts RSA only). The agent keeps them unlocked; on macOS the passphrase sits in the login keychain. These commits aren't signed. On Windows the ssh-agent service ships disabled, and enabling it needs admin rights; the wizard says what to run when it can't.

1Password generates only Ed25519 and RSA keys, so RSA-4096 there; Ed25519 isn't used at all.

### Private values

Some values must not sit in this public repository: which GitHub organisation's repositories use the work identity, and the address of `agent-container`. They live in two local files that the tracked configs include:

- `~/.gitconfig.local`, included last by `~/.gitconfig`:

  ```ini
  [includeIf "hasconfig:remote.*.url:https://github.com/<work-org>/**"]
  	path = ~/.gitconfig-work
  [includeIf "hasconfig:remote.*.url:git@github.com:<work-org>/**"]
  	path = ~/.gitconfig-work
  ```

- `~/.ssh/config.local`, included first by `~/.ssh/config`:

  ```
  Host agent-container
  	HostName <address>
  ```

On personal machines the apply writes both from the 1Password item `dotfiles` (fields `work-github-org` and `agent-container-ip`), once, while a file is missing. To fetch them again, delete the file and `~/.local/state/chezmoi-once/private-config`. Elsewhere, write them by hand.

---

## Personal vs. work machines

The machine type decides what gets installed:

- **Personal Macs:** 1Password and its CLI, Little Snitch, Tailscale, iStat Menus, Linear, Figma, Notion, JetBrains Toolbox, Android Studio, Signal, WhatsApp, Telegram, LocalSend, Shapr3D, Qobuz, Ejectify, Docker Desktop, and for local models Unsloth Desktop, llama.cpp and the Hugging Face CLI. Git commits are signed with the 1Password SSH agent. The `claude-work` profile (`ccp work`) sits next to the personal `claude`.
- **Personal Linux (Arch):** 1Password CLI, Tailscale, Telegram, Signal, WhatsApp, Obsidian.
- **Work machines:** the shared app set and dev tools only. Docker Desktop only with a licence; otherwise colima runs the engine for the docker CLI (`colima start` when you need it). `~/.claude` and `~/.codex` get a small, safe config: secrets are never read, and pushes and publishes ask first.

Alfred 6 replaces Spotlight on Cmd+Space only when you pick it as the launcher. Cmd+Shift+Space is freed for 1Password on every Mac: the system shortcut and Siri's shortcut on it are turned off.

### Local models

Models live in one place that every engine can read, `~/Models/<creator>/<model>/`:

```bash
hf download <creator>/<model> --local-dir ~/Models/<creator>/<model>
```

`HF_HOME` points into `~/Models/.hf-cache` and `LLAMA_ARG_MODELS_DIR` at `~/Models`, set in `~/.zshrc` and, for GUI apps such as Unsloth, by a LaunchAgent.

## Day to day## Day to day

```bash
chezmoi update   # pull and apply
chezmoi diff     # preview what an apply would change
chezmoi apply    # apply local edits from the source directory
chezmoi edit-config   # change an answer to the first-run prompts
```

`run_once_` scripts re-run whenever their rendered content changes, so every step in them checks before it installs.

---

## Repository layout

```
.
├── .chezmoi.toml.tmpl            # first-run prompts → template data
├── .chezmoiignore                # per-OS and per-machine-type exclusions
├── .chezmoiexternal.toml         # ~/.config/nvim from lplatzer/nvim
├── .chezmoitemplates/            # shared bodies: Claude settings, agent rules, winget config, distro
├── install.sh                    # fresh-machine bootstrap (macOS, Linux)
├── Brewfile.tmpl                 # Homebrew: nvim preview libraries, AeroSpace, htop, make
├── dot_zshrc.tmpl, dot_zprofile.tmpl, dot_zsh_plugins.txt
├── dot_gitconfig*.tmpl           # git identity per host, work identity, signing
├── dot_aerospace.toml            # AeroSpace (macOS)
├── dot_glzr/                     # GlazeWM (Windows)
├── dot_config/                   # mise, starship, lazygit, hypr, waybar, …
├── dot_claude/, dot_codex/       # agent config, work machines only
├── private_Library/              # keyboard layout, lazygit link, models LaunchAgent (macOS)
├── AppData/                      # Windows Terminal settings
├── private_dot_ssh/config.tmpl   # SSH config: 1Password agent or key files, per git host
├── run_*                         # install and configure scripts, see Quick start
├── scripts/                      # fresh-machine wizards and ssh-keys.sh (not deployed)
└── docs/adr/                     # architecture decisions (not deployed)
```
