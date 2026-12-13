local theme = require("theme.colors")

hl.config({
    general = {
        layout = "dwindle",
        gaps_in = 4, -- Each tiled neighbor contributes half of the 8 px gap.
        gaps_out = 8,
        border_size = 1,
        col = {
            active_border = "rgba(" .. theme.primary .. "ee)",
            inactive_border = "rgba(" .. theme.outline_variant .. "aa)",
        },
        resize_on_border = true,
        extend_border_grab_area = 8,
        hover_icon_on_border = true,
        allow_tearing = false,
    },
    decoration = {
        rounding = 12,
        rounding_power = 2,
        dim_inactive = true,
        dim_strength = 0.08,
        active_opacity = 0.90,
        inactive_opacity = 0.88,
        fullscreen_opacity = 1.0,
        shadow = {
            enabled = true,
            render_power = 3,
            color = "rgba(00000055)",
        },
        blur = {
            enabled = true,
            ignore_opacity = false,
            new_optimizations = true,
            vibrancy = 0.14,
        },
    },
    dwindle = { preserve_split = true },
    master = { new_status = "master" },
    scrolling = { fullscreen_on_one_column = true },
    layers = { allow_new_top_layers_over_existing_fullscreen = false },
})
