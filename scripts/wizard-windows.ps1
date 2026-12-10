# Fresh-PC wizard: the Windows steps chezmoi apply can't do on its own (policy
# checks, admin-only settings, sign-ins). Same stage-by-stage flow as
# scripts/wizard-mac.sh. Run it from Windows PowerShell; it works before chezmoi is
# installed, so the first stages can unblock the apply:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\wizard-windows.ps1
# Every stage checks first and says so when it's already done, so a re-run is safe.

$ErrorActionPreference = 'Continue'
$script:Index = 0
$script:Skipped = New-Object System.Collections.Generic.List[string]
$TotalStages = 10

function Clear-Stage { try { Clear-Host } catch { } }
function Stage([string]$Name) {
  Clear-Stage
  $script:Index++
  Write-Host ""
  Write-Host ("> Stage {0}/{1} - {2}" -f $script:Index, $TotalStages, $Name) -ForegroundColor Blue
}
function Say([string]$Text)  { Write-Host "  $Text" }
function Step([string]$Text) { Write-Host "  * $Text" -ForegroundColor Cyan }
function Note([string]$Text) { Write-Host "  $Text" -ForegroundColor DarkGray }
function Ok([string]$Text)   { Write-Host "  OK $Text" -ForegroundColor Green }
function Warn([string]$Text) { Write-Host "  ! $Text" -ForegroundColor Yellow }
function Skip([string]$Text) { $script:Skipped.Add($Text); Warn $Text }
function Pause-Step([string]$Text = 'Press Enter to continue') { [void](Read-Host "  $Text") }
function Confirm-Step([string]$Question) { (Read-Host "  ? $Question [y/N]") -match '^[Yy]' }
function Open-Url([string]$Url) { Write-Host "  -> opening $Url" -ForegroundColor Green; Start-Process $Url }
function Test-Admin {
  ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

Clear-Stage
Write-Host ""
Write-Host "  Fresh PC: manual steps" -ForegroundColor Blue
Note "$TotalStages stages. Stop any time with Ctrl-C and re-run later."
Pause-Step 'Ready to start?'

# ── 1. Execution policy ────────────────────────────────────────────────────
Stage 'PowerShell execution policy'
Say 'chezmoi runs its .ps1 scripts with a process-scope Bypass. That works unless'
Say 'Group Policy sets MachinePolicy or UserPolicy, which overrides it.'
Get-ExecutionPolicy -List | Format-Table -AutoSize | Out-String | Write-Host
$gpo = Get-ExecutionPolicy -List | Where-Object { $_.Scope -in 'MachinePolicy', 'UserPolicy' -and $_.ExecutionPolicy -ne 'Undefined' }
if (-not $gpo) {
  Ok 'No Group Policy override: the scripts can run.'
} elseif ($gpo.ExecutionPolicy -contains 'Restricted' -or $gpo.ExecutionPolicy -contains 'AllSigned') {
  Skip "Group Policy sets the execution policy to $($gpo.ExecutionPolicy -join ', '). Ask IT for RemoteSigned or an exception; chezmoi's scripts can't run until then."
} else {
  Ok "Group Policy sets $($gpo.ExecutionPolicy -join ', '), which lets local scripts run."
}
Pause-Step

# ── 2. winget and the Store source ─────────────────────────────────────────
Stage 'winget and the Microsoft Store source'
if (Get-Command winget -ErrorAction SilentlyContinue) {
  Ok "winget $(winget --version)"
  $sources = winget source list 2>$null | Out-String
  if ($sources -match 'msstore') { Ok 'The msstore source is available (ChatGPT comes from it).' }
  else { Skip 'The msstore source is missing or blocked: install ChatGPT by hand, or ask IT.' }
} else {
  Skip 'winget is missing: install "App Installer" from the Microsoft Store, then re-run this wizard.'
  Open-Url 'ms-windows-store://pdp/?productid=9NBLGGH4NNS1'
}
Pause-Step

# ── 3. OpenSSH client ──────────────────────────────────────────────────────
Stage 'OpenSSH client'
Say 'Windows Terminal, VS Code Remote and git over SSH use the built-in ssh.exe.'
if (Get-Command ssh.exe -ErrorAction SilentlyContinue) {
  Ok "ssh.exe found: $((Get-Command ssh.exe).Source)"
} else {
  Step 'Settings -> System -> Optional features -> View features -> "OpenSSH Client" -> Install.'
  Open-Url 'ms-settings:optionalfeatures'
  Note 'If the feature list is locked, IT has removed it: ask them to add OpenSSH.Client.'
  Pause-Step 'Installed? Press Enter to check.'
  if (Get-Command ssh.exe -ErrorAction SilentlyContinue) { Ok 'ssh.exe found' } else { Skip 'OpenSSH client still missing (open a new terminal and check ssh -V)' }
}
Pause-Step

# ── 4. chezmoi apply ───────────────────────────────────────────────────────
Stage 'chezmoi apply'
if (-not (Get-Command chezmoi -ErrorAction SilentlyContinue)) {
  if (Confirm-Step 'Install chezmoi with winget now?') {
    winget install --id twpayne.chezmoi --exact --accept-source-agreements --accept-package-agreements
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + [Environment]::GetEnvironmentVariable('Path', 'Machine')
  }
}
if (Get-Command chezmoi -ErrorAction SilentlyContinue) {
  Say 'The first apply asks for your name, emails and the machine type (pick "work"),'
  Say 'then installs the apps (one UAC prompt) and writes the configs.'
  if (Confirm-Step 'Run chezmoi init --apply lplatzer/dotfiles now? (Re-running is safe.)') {
    chezmoi init --apply lplatzer/dotfiles
    if ($LASTEXITCODE -ne 0) { Skip "chezmoi apply exited with $($LASTEXITCODE): scroll up for the failing step, fix it, run chezmoi apply again" }
  } else { Skip 'chezmoi init --apply lplatzer/dotfiles' }
} else {
  Skip 'chezmoi is not installed (winget install twpayne.chezmoi)'
}
Pause-Step

# ── 5. SSH agent and keys ──────────────────────────────────────────────────
Stage 'SSH agent and keys for git'
$data = $null
try { $data = chezmoi data --format json 2>$null | ConvertFrom-Json } catch { }
$personal = ($data -and $data.is_personal)
$pm = if ($data -and $data.password_manager) { $data.password_manager } elseif ($personal) { '1password' } else { 'none' }
$hosts = if ($data -and $data.git_hosts) { @($data.git_hosts) } else { @('github') }
$agent = Get-Service ssh-agent -ErrorAction SilentlyContinue
if ($pm -eq '1password') {
  # 1Password serves keys on the same pipe as the Windows agent, so that service must be off.
  Say "1Password's SSH agent serves your keys: Settings -> Developer -> Use the SSH agent."
  if ($agent -and $agent.StartType -ne 'Disabled') {
    if (Test-Admin) {
      Stop-Service ssh-agent -ErrorAction SilentlyContinue; Set-Service ssh-agent -StartupType Disabled
      Ok 'Windows ssh-agent service stopped and disabled (1Password takes its place)'
    } else {
      Skip 'Disable the Windows ssh-agent service (admin PowerShell): Stop-Service ssh-agent; Set-Service ssh-agent -StartupType Disabled'
    }
  }
} elseif ($agent) {
  # Key files with a passphrase: the agent service keeps them unlocked. It ships disabled.
  if ($agent.StartType -eq 'Disabled' -or $agent.Status -ne 'Running') {
    if (Test-Admin) {
      Set-Service ssh-agent -StartupType Automatic; Start-Service ssh-agent
      Ok 'ssh-agent service set to start automatically'
    } else {
      Skip 'Start the ssh-agent service once you have admin (admin PowerShell): Set-Service ssh-agent -StartupType Automatic; Start-Service ssh-agent'
    }
  } else { Ok 'ssh-agent service is running' }
}
if ($personal) {
  Say 'Personal PC: the keys are in your 1Password vault. Nothing to create.'
} else {
  $sshDir = Join-Path $HOME '.ssh'
  New-Item -ItemType Directory -Force $sshDir | Out-Null
  foreach ($h in $hosts) {
    $label = if ($h -eq 'github') { 'GitHub' } else { 'Azure DevOps' }
    $pub = Join-Path $sshDir "$h.pub"
    if (Test-Path $pub) { Ok "$label key exists ($pub)"; continue }
    if ($pm -eq '1password') {
      Step "1Password: New Item -> SSH Key -> Generate -> RSA 4096, title '$label SSH key ($env:COMPUTERNAME)'."
      Step "Copy its public key and save it as $pub (ssh uses it to pick that key)."
      Pause-Step 'Saved? Press Enter.'
      if (-not (Test-Path $pub)) { Skip "$label public key not saved as $pub"; continue }
    } else {
      # GitHub: ECDSA P-384; Azure DevOps accepts RSA only. No Ed25519 by choice.
      $type = if ($h -eq 'github') { @('-t', 'ecdsa', '-b', '384') } else { @('-t', 'rsa', '-b', '4096') }
      Say "${label}: choose a passphrase for the new key."
      & ssh-keygen.exe @type -C "$label ($env:COMPUTERNAME)" -f (Join-Path $sshDir $h)
      if (-not (Test-Path $pub)) { Skip "$label key not created (ssh-keygen)"; continue }
      if ((Get-Service ssh-agent -ErrorAction SilentlyContinue).Status -eq 'Running') { & ssh-add.exe (Join-Path $sshDir $h) }
    }
    Get-Content $pub | Set-Clipboard
    if ($h -eq 'github') {
      Step "Add it on GitHub as an Authentication key (it is on the clipboard)."
      Open-Url 'https://github.com/settings/ssh/new'
    } else {
      Step 'Add it in Azure DevOps: User settings -> SSH public keys -> New key (it is on the clipboard).'
      Open-Url 'https://dev.azure.com'
    }
    Pause-Step 'Added? Press Enter.'
  }
}
Pause-Step

# ── 6. Claude desktop WSL policy ───────────────────────────────────────────
Stage 'Claude desktop: WSL sessions policy'
Say 'Claude desktop reaches the dev environment in WSL. An admin policy can turn that off:'
Note 'HKLM\SOFTWARE\Policies\Claude  disableWslSessions'
$policy = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Claude' -Name 'disableWslSessions' -ErrorAction SilentlyContinue
if (-not $policy) {
  Ok 'Not set: WSL sessions are allowed.'
} elseif ($policy.disableWslSessions -eq 0) {
  Ok 'Set to 0: WSL sessions are allowed.'
} else {
  Warn "Set to $($policy.disableWslSessions): WSL sessions are disabled."
  if ((Test-Admin) -and (Confirm-Step 'Set it to 0 now (you are running as admin)?')) {
    Set-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Claude' -Name 'disableWslSessions' -Value 0 -Type DWord
    Ok 'Set to 0. Restart Claude desktop.'
  } else {
    Skip 'Claude WSL sessions are disabled by policy: ask IT to set HKLM\SOFTWARE\Policies\Claude\disableWslSessions to 0 (or remove it)'
  }
}
Pause-Step

# ── Rex ────────────────────────────────────────────────────────────────────
Stage 'Rex: server and the alpha client'
if (Get-Command rex -ErrorAction SilentlyContinue) {
  Ok 'The Rex server is installed (chezmoi apply did it).'
} elseif (Test-Admin) {
  if (Confirm-Step 'Install the Rex server now (adds the rex winget source)?') {
    winget source add --name rex --arg https://pkgs.superlogical.com/rex/winget --type Microsoft.Rest --accept-source-agreements
    winget install --id Superlogical.RexServer --source rex --exact --silent --accept-package-agreements --accept-source-agreements
    Note 'Then run chezmoi apply again: it starts the server at sign-in.'
  }
} else {
  Skip 'Rex server: needs admin once for the winget source. Re-run this wizard as admin when you have it.'
}
Say 'Rex for Windows (the app) is an alpha for enrolled testers; Windows Terminal stays until then.'
$rexUrl = Read-Host '  ? Rex for Windows alpha download URL (Enter skips)'
if ($rexUrl) {
  $ext = [IO.Path]::GetExtension(([Uri]$rexUrl).AbsolutePath); if (-not $ext) { $ext = '.exe' }
  $exe = Join-Path $env:TEMP "rex-windows-setup$ext"   # .exe or .msi; Start-Process runs either
  try {
    Invoke-WebRequest -Uri $rexUrl -OutFile $exe -UseBasicParsing
    Start-Process -FilePath $exe -Wait
    Ok 'Rex for Windows installer finished.'
  } catch { Warn "Rex for Windows download or install failed: $_" }
  finally { Remove-Item $exe -ErrorAction SilentlyContinue }
} else { Note 'Skipped; the next wizard run asks again.' }
Pause-Step

# ── 7. Sign-ins and licences ───────────────────────────────────────────────
Stage 'Sign-ins and licences'
Say 'Open each app once and sign in. They are all in the Start menu after the apply.'
Step 'Claude: sign in with your work account.'
Step 'ChatGPT: sign in; for Codex, Settings -> agent environment -> WSL if you work in WSL.'
Step 'superwhisper: sign in (one licence covers Mac and Windows).'
Step 'Logi Options+: pair the mouse; Keymapp: connect the keyboard once.'
Step 'PowerToys: Settings -> Command Palette -> enabled (Win+Alt+Space replaces Alfred).'
Pause-Step

# ── 8. GlazeWM ─────────────────────────────────────────────────────────────
Stage 'GlazeWM: start at login and test the Hyper key'
$startup = Join-Path ([Environment]::GetFolderPath('Startup')) 'GlazeWM.lnk'
$glaze = Get-Command glazewm -ErrorAction SilentlyContinue
if (-not $glaze) { $glaze = Get-ChildItem "$env:ProgramFiles\glzr.io\GlazeWM\glazewm.exe", "$env:LOCALAPPDATA\Programs\glzr.io\GlazeWM\glazewm.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 }
if (Test-Path $startup) {
  Ok 'GlazeWM already starts at login.'
} elseif ($glaze -and (Confirm-Step 'Start GlazeWM at login (shortcut in your Startup folder)?')) {
  $target = if ($glaze.Source) { $glaze.Source } else { $glaze.FullName }
  $lnk = (New-Object -ComObject WScript.Shell).CreateShortcut($startup)
  $lnk.TargetPath = $target
  $lnk.Save()
  Ok "Startup shortcut created ($target)"
  Start-Process $target
} elseif (-not $glaze) {
  Skip 'GlazeWM not found: rerun chezmoi apply (winget glzr-io.glazewm)'
}
Say 'Test the Hyper key (Ctrl+Alt+Win from the thumb key):'
Step 'Hyper+H/J/K/L moves focus, Hyper+1..0 switches workspace, Hyper+Enter opens Terminal.'
Step 'Hyper+Shift+L should move a window right. If LinkedIn or Office opens instead, the'
Step 'Office-key chord (Ctrl+Alt+Shift+Win) is grabbing it.'
Note 'Escape hatch: Hyper+Shift+P pauses all GlazeWM bindings.'
if (Confirm-Step 'Did Office or LinkedIn open?') {
  Note 'Community fix (unverified by Microsoft): point the ms-officeapp handler at a no-op, per user.'
  if (Confirm-Step 'Apply it now (HKCU, no admin; undo by deleting HKCU\Software\Classes\ms-officeapp)?') {
    New-Item -Path 'HKCU:\Software\Classes\ms-officeapp\Shell\Open\Command' -Force | Out-Null
    Set-ItemProperty -Path 'HKCU:\Software\Classes\ms-officeapp\Shell\Open\Command' -Name '(default)' -Value 'rundll32'
    Ok 'Applied. Sign out and in, then test Hyper+Shift+L again and note the result in WS-33.'
  } else { Skip 'Office-key chord still collides with Hyper+Shift (WS-33)' }
}
Pause-Step

# ── 9. Keyboard layouts ────────────────────────────────────────────────────
Stage 'Keyboard layouts'
Say 'The MSKLC-built installers for lplatzer-layout and EnDeu-Y-ISO come from WS-29,'
Say 'which has not delivered them yet. Once it has, the Windows host script runs them.'
Note 'Until then: nothing to do here.'
Pause-Step

# ── Summary ────────────────────────────────────────────────────────────────
Clear-Stage
Write-Host ""
Write-Host '  Done' -ForegroundColor Green
if ($script:Skipped.Count) {
  Warn 'Still to do by hand:'
  $script:Skipped | ForEach-Object { Note "  - $_" }
}
Write-Host ""
