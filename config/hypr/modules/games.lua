-- Apply fullscreen once at window creation. Super + F still toggles it.
-- Match game windows by class, never all Wine, Java or XWayland clients.
local classes = {
    "steam_app_[0-9]+",
    "gamescope",
    "gamescope-wl",
    -- Add game-specific class patterns here, e.g. "MyGame[.]exe".
}

hl.window_rule({
    name = "games-fullscreen",
    match = {
        class = "(?i)^(" .. table.concat(classes, "|") .. ")$",
        title = "negative:(?i).*(launcher|mod organizer|crash reporter|crash handler|splash screen).*",
    },
    fullscreen = true,
})
