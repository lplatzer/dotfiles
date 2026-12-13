-- Hyprland keybinds — the Linux half of a cross-platform tiling setup.
-- Mirrors ~/.aerospace.toml on macOS where both can do the same thing. Loaded via
-- require("keybinds") from hyprland.lua.
--
-- WM mod = HYPER = CTRL ALT SUPER (THREE modifiers, Shift excluded so it stays
-- free for the move/shifted variants). One key on the ZSA (thumb key mapped to
-- Left Ctrl + Left Alt + Left GUI); on the Wooting 60HE press the three together.
--
-- Every bind carries a description: Hyper+/ lists them all (searchable), and
-- Hyper+Space opens a menu with the same actions. Both are ~/.local/bin/hypr-menu.
-- Keyboards without Print or media keys (Wooting 60HE) get Hyper alternatives.

local mod  = "CTRL + ALT + SUPER" -- modifiers must be joined with " + " in the Lua API
local menu = "$HOME/.local/bin/hypr-menu"

local function bind(keys, action, description, opts)
	opts = opts or {}
	opts.description = description
	hl.bind(keys, action, opts)
end

-- Layout presets for the master layout (see hyprland.lua). Per workspace.
local function preset(orientation, mfact)
	return function()
		hl.dispatch(hl.dsp.layout("orientation" .. orientation))
		hl.dispatch(hl.dsp.layout("mfact exact " .. mfact))
	end
end

-- ── Help & menus ─────────────────────────────────────────────────────────────
bind(mod .. " + slash", hl.dsp.exec_cmd(menu .. " keys"), "Help: list all keybindings")
bind(mod .. " + Space", hl.dsp.exec_cmd(menu),            "Menu: layouts, screenshots, clipboard, power")

-- ── Apps ─────────────────────────────────────────────────────────────────────
-- Rex when installed (run_install-rex.sh), otherwise ghostty.
bind(mod .. " + Return",
	hl.dsp.exec_cmd([[if [ -x "$HOME/.local/bin/rex" ]; then exec "$HOME/.local/bin/rex"; else exec ghostty; fi]]),
	"Open terminal")
bind("SUPER + Space",           hl.dsp.exec_cmd("walker"), "App launcher")
bind(mod .. " + SHIFT + V",     hl.dsp.exec_cmd(menu .. " clipboard"), "Clipboard history")

-- ── Layout presets (per workspace) ───────────────────────────────────────────
bind(mod .. " + W", preset("center", 0.6), "Layout: Wide — 1/5 | 3/5 | 1/5")
bind(mod .. " + E", preset("left", 0.5),   "Layout: Even — 1/2 | 1/2, more windows stack right")
bind(mod .. " + SHIFT + Return", hl.dsp.layout("swapwithmaster"), "Make focused window the main one")

-- Main window width, as Hyper+Z X C V B on macOS
bind(mod .. " + Z", hl.dsp.layout("mfact exact 0.25"),  "Main window width 1/4")
bind(mod .. " + X", hl.dsp.layout("mfact exact 0.333"), "Main window width 1/3")
bind(mod .. " + C", hl.dsp.layout("mfact exact 0.5"),   "Main window width 1/2")
bind(mod .. " + V", hl.dsp.layout("mfact exact 0.667"), "Main window width 2/3")
bind(mod .. " + B", hl.dsp.layout("mfact exact 0.75"),  "Main window width 3/4")

-- ── Window state ─────────────────────────────────────────────────────────────
bind(mod .. " + Q",             hl.dsp.window.close(),                     "Close window")
bind(mod .. " + F",             hl.dsp.window.fullscreen(),                "Fullscreen")
bind(mod .. " + SHIFT + Space", hl.dsp.window.float({ action = "toggle" }), "Float / tile window")
bind(mod .. " + minus", hl.dsp.window.resize({ x = -50, y = 0 }), "Shrink window (hold)", { repeating = true })
bind(mod .. " + equal", hl.dsp.window.resize({ x = 50, y = 0 }),  "Grow window (hold)",   { repeating = true })

-- ── Focus (vim h/j/k/l) ──────────────────────────────────────────────────────
bind(mod .. " + H", hl.dsp.focus({ direction = "left" }),  "Focus left")
bind(mod .. " + J", hl.dsp.focus({ direction = "down" }),  "Focus down")
bind(mod .. " + K", hl.dsp.focus({ direction = "up" }),    "Focus up")
bind(mod .. " + L", hl.dsp.focus({ direction = "right" }), "Focus right")

-- ── Move window (swaps with the neighbour: Wide layout = between the columns) ──
bind(mod .. " + SHIFT + H", hl.dsp.window.move({ direction = "left" }),  "Move window left")
bind(mod .. " + SHIFT + J", hl.dsp.window.move({ direction = "down" }),  "Move window down")
bind(mod .. " + SHIFT + K", hl.dsp.window.move({ direction = "up" }),    "Move window up")
bind(mod .. " + SHIFT + L", hl.dsp.window.move({ direction = "right" }), "Move window right")

-- ── Workspaces 1–10 ──────────────────────────────────────────────────────────
-- Same description on all ten, so the keybinding list shows one line per kind.
for i = 1, 10 do
	local key = tostring(i % 10)
	bind(mod .. " + " .. key,           hl.dsp.focus({ workspace = i }),       "Go to workspace 1–10")
	bind(mod .. " + SHIFT + " .. key,   hl.dsp.window.move({ workspace = i }), "Move window to workspace 1–10")
end
bind(mod .. " + Tab",         hl.dsp.focus({ workspace = "previous" }),  "Previous workspace")
bind(mod .. " + SHIFT + Tab", hl.dsp.workspace.move({ monitor = "+1" }), "Move workspace to next monitor")

-- ── Mouse ────────────────────────────────────────────────────────────────────
bind(mod .. " + mouse:272", hl.dsp.window.drag(),   "Drag to move window",   { mouse = true })
bind(mod .. " + mouse:273", hl.dsp.window.resize(), "Drag to resize window", { mouse = true })

-- ── Screenshots (grim + slurp + satty) — Print keys and Hyper+S for 60% boards ─
local shot_edit = [[grim -g "$(slurp)" - | satty --filename -]]
local shot_clip = [[grim -g "$(slurp)" - | wl-copy]]
bind(mod .. " + S",         hl.dsp.exec_cmd(shot_edit),          "Screenshot region → annotate")
bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd(shot_clip),          "Screenshot region → clipboard")
bind("Print",               hl.dsp.exec_cmd(shot_edit),          "Screenshot region → annotate")
bind(mod .. " + Print",     hl.dsp.exec_cmd(shot_clip),          "Screenshot region → clipboard")
bind("SHIFT + Print",       hl.dsp.exec_cmd("grim - | wl-copy"), "Screenshot screen → clipboard")

-- ── Session ──────────────────────────────────────────────────────────────────
-- Exit lives on Hyper+Shift+Escape (not next to a preset key) and in the menu.
bind(mod .. " + Escape",         hl.dsp.exec_cmd("hyprlock"),   "Lock screen")
bind(mod .. " + SHIFT + Escape", hl.dsp.exec_cmd(menu .. " power"), "Power menu: log out, suspend, reboot, shut down")

-- ── Media keys (pipewire-pulse + wireplumber) — Fn layer on the Wooting ──────
bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), "Volume up",       { locked = true, repeating = true })
bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      "Volume down",     { locked = true, repeating = true })
bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     "Mute",            { locked = true })
bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   "Mute microphone", { locked = true })

-- ── Brightness (brightnessctl) ───────────────────────────────────────────────
bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), "Brightness up",   { locked = true, repeating = true })
bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), "Brightness down", { locked = true, repeating = true })
