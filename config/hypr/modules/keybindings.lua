local dsp = hl.dsp
local capture = '"$HOME/.config/hypr/scripts/screenshot" '
hl.bind("SUPER + RETURN", dsp.exec_cmd("kitty"))
hl.bind("SUPER + E", dsp.exec_cmd("dolphin"))
hl.bind("SUPER + W", dsp.exec_cmd('gtk-launch "$(xdg-settings get default-web-browser)"'))
hl.bind("SUPER + X", dsp.exec_cmd("skwd-wall-v2"))
-- Keep search available if Quickshell is restarting.
hl.bind("Super_L", dsp.exec_cmd("qs -c desktop ipc call desktop toggle launcher || fuzzel"), { release = true })
hl.bind("SUPER + Q", dsp.window.close())
hl.bind("SUPER + C", dsp.window.close())
hl.bind("SUPER + F", dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind("SUPER + SPACE", dsp.window.float({ action = "toggle" }))
hl.bind("SUPER + P", dsp.window.pseudo())
hl.bind("SUPER + J", dsp.layout("togglesplit"))
hl.bind("SUPER + S", dsp.workspace.toggle_special("magic"))
hl.bind("SUPER + SHIFT + S", dsp.exec_cmd(capture .. "region"))
hl.bind("Print", dsp.exec_cmd(capture .. "full"))

for _, direction in ipairs({ "left", "right", "up", "down" }) do
    hl.bind("SUPER + " .. direction, dsp.focus({ direction = direction }))
    hl.bind("SUPER + ALT + " .. direction, dsp.window.move({ direction = direction }))
end

for i = 1, 10 do
    local key = i % 10
    hl.bind("SUPER + " .. key, dsp.focus({ workspace = i }))
    hl.bind("ALT + " .. key, dsp.window.move({ workspace = i }))
end

hl.bind("SUPER + mouse_down", dsp.focus({ workspace = "e+1" }))
hl.bind("SUPER + mouse_up", dsp.focus({ workspace = "e-1" }))
hl.bind("SUPER + mouse:272", dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", dsp.window.resize(), { mouse = true })

-- Keep hardware controls functional even while the shell restarts.
local function adjust(command)
    return hl.dsp.exec_cmd(command .. " && qs -c desktop ipc call osd revealLevels")
end
hl.bind(
	"XF86AudioRaiseVolume",
	adjust("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioLowerVolume",
	adjust("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioMute",
	adjust("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioMicMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
	{ locked = true, repeating = true }
)
hl.bind("XF86MonBrightnessUp", adjust("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", adjust("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

-- Pick a source color for this wallpaper, or return it to automatic extraction.
hl.bind("SUPER + SHIFT + X", dsp.exec_cmd("python3 ~/.config/hypr/theme/accent.py pick"))
hl.bind("SUPER + CTRL + X", dsp.exec_cmd("python3 ~/.config/hypr/theme/accent.py reset"))
