for i = 1, 5 do
    hl.workspace_rule({ workspace = tostring(i), persistent = true })
end

hl.window_rule({
	-- Ignore maximize requests from all apps. You'll probably like this.
	name = "suppress-maximize-events",
	match = { class = ".*" },

	suppress_event = "maximize",
})

hl.window_rule({
	-- Fix some dragging issues with XWayland
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},

	no_focus = true,
})

-- Hyprland-run windowrule
hl.window_rule({
	name = "move-hyprland-run",
	match = { class = "hyprland-run" },

	move = "20 monitor_h-120",
	float = true,
})

-- Blur only the painted capsules. Keep the gaps clear.
hl.layer_rule({
    name = "desktop-glass",
    match = { namespace = "^(waybar|desktop-(notifications|toast|launcher|calendar|power|network|bluetooth|notes|osd))$" },
    blur = true,
    ignore_alpha = 0.12,
    blur_popups = true,
})
hl.window_rule({
    name = "network-menu",
    match = { class = "^network-menu$" },
    float = true,
    center = true,
})

-- Preserve Kitty's own background alpha and opaque glyphs.
hl.window_rule({
    name = "kitty-native-glass",
    match = { class = "^kitty$" },
    opacity = "1.0 override 1.0 override 1.0 override",
})

-- Place managed tray windows under the right capsule. Menus stay native popups.
hl.window_rule({
    name = "blueman-tray",
    match = { class = "(?i)^(blueman-manager|org[.]blueman[.]Manager|blueman-adapters)$" },
    float = true,
    size = "560 480",
    move = "monitor_w-window_w-10 56",
    opacity = "0.88 override",
})
hl.window_rule({
    name = "qlipper-tray",
    match = { class = "(?i)^(qlipper|org[.]qlipper[.]qlipper)$" },
    float = true,
    move = "monitor_w-window_w-10 56",
    opacity = "0.88 override",
})
