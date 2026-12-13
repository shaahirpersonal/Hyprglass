"""Translate the validated dark palette into the installed GTK and QtEngine roles."""

def gtk(c, version):
    roles = {
        "accent_color": "primary", "accent_bg_color": "primary", "accent_fg_color": "on_primary",
        "destructive_color": "error", "destructive_bg_color": "error", "destructive_fg_color": "on_error",
        "headerbar_backdrop_color": "surface_container_low", "sidebar_backdrop_color": "surface_container_low",
        "sidebar_border_color": "outline_variant", "secondary_sidebar_backdrop_color": "surface_container",
        "sidebar_row_active_bg_color": "primary_container", "sidebar_row_active_fg_color": "on_primary_container",
        "theme_bg_color": "surface", "theme_fg_color": "on_surface", "theme_base_color": "surface_container_lowest",
        "theme_text_color": "on_surface", "theme_selected_bg_color": "primary", "theme_selected_fg_color": "on_primary",
        "theme_unfocused_selected_bg_color": "primary_container", "theme_unfocused_selected_fg_color": "on_primary_container",
        "inverse_on_surface": "surface", "inverse_surface": "on_surface", "inverse_primary": "on_primary",
        "surface_container_highest": "surface_container_highest", "surface_container_high": "surface_container_high",
        "on_surface_variant": "on_surface_variant", "surface_variant": "outline_variant", "outline": "outline",
        "borders": "outline_variant", "unfocused_borders": "outline_variant"
    }
    for role, surface in {
        "window": "surface", "view": "surface_container_lowest", "headerbar": "surface_container",
        "sidebar": "surface_container_low", "secondary_sidebar": "surface_container",
        "card": "surface_container", "dialog": "surface_container_high", "popover": "surface_container_high",
        "overview": "surface_container_lowest", "thumbnail": "surface_container_high"
    }.items():
        roles[role + "_bg_color"] = surface
        roles[role + "_fg_color"] = "on_surface"
    css = "".join(f"@define-color {name} {c[role]};\n" for name, role in roles.items())
    for name, role in {"accent": "primary", "accent_vibrant": "primary", "popover_fg": "on_surface",
                       "inverse_primary": "on_primary", "inverse_on_surface": "surface"}.items():
        for state, alpha in (("hover", 0.09), ("active", 0.18)):
            suffix = "" if name.startswith("inverse_") else "_color"
            css += f"@define-color {name}_{state}{suffix} alpha({c[role]}, {alpha});\n"
    if version == 4:
        # Modern libadwaita uses CSS variables. Older widget rules still reference named colors.
        css += ":root {\n"
        for name, role in roles.items():
            if name.endswith("_color") and not name.startswith("theme_"):
                css += f"  --{name.replace('_', '-')} : {c[role]};\n"
        css += "}\n"
    return css


def qtengine(c, green, yellow):
    sections = {
        "General": {"Name": "Hyprland Wallpaper", "ColorScheme": "HyprlandWallpaper"},
        "KDE": {"contrast": 4},
        "ColorEffects:Inactive": {"Enable": "false"},
        "ColorEffects:Disabled": {"ColorEffect": 0, "ContrastEffect": 1, "ContrastAmount": 0.5,
                                  "IntensityEffect": 0},
    }
    for name, bg, alt in [
        ("Window", "surface", "surface_container_low"),
        ("View", "surface_container_lowest", "surface_container_low"),
        ("Button", "surface_container", "surface_container_high"),
        ("Header", "surface_container", "surface_container_high"),
        ("Complementary", "surface_container_low", "surface_container"),
        ("Tooltip", "surface_container_high", "surface_container_highest"),
        ("Selection", "primary", "primary"),
    ]:
        selected = name == "Selection"
        text = c["on_primary" if selected else "on_surface"]
        fields = dict(BackgroundNormal=c[bg], BackgroundAlternate=c[alt],
                      ForegroundNormal=text, ForegroundActive=text, ForegroundInactive=c["outline"],
                      ForegroundLink=c["primary"], ForegroundVisited=c["tertiary"],
                      ForegroundNegative=c["error"], ForegroundNeutral=yellow, ForegroundPositive=green,
                      DecorationFocus=c["primary"], DecorationHover=c["tertiary"])
        if selected:
            for key in fields:
                if key.startswith("Foreground"):
                    fields[key] = text
        sections["Colors:" + name] = fields
    sections["WM"] = dict(activeBackground=c["surface_container"], activeForeground=c["on_surface"],
                          inactiveBackground=c["surface_container_low"], inactiveForeground=c["on_surface_variant"])
    return "".join(f"[{name}]\n" + "".join(f"{k}={v}\n" for k, v in fields.items()) + "\n"
                   for name, fields in sections.items()).rstrip() + "\n"
