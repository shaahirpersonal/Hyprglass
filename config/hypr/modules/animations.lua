hl.config({ animations = { enabled = true } })
hl.curve("pop", { type = "spring", mass = 1, stiffness = 360, damping = 21 })
hl.curve("glide", { type = "spring", mass = 1, stiffness = 320, damping = 25 })
hl.curve("soft", { type = "bezier", points = { { 0.2, 0.8 }, { 0.25, 1 } } })

-- Reapply only the visual settings affected by a power transition.
local function apply(battery)
    hl.config({ decoration = {
        blur = { size = battery and 5 or 7, passes = battery and 1 or 2 },
        shadow = { range = battery and 10 or 16 },
    } })
    local function animation(leaf, speed, spring, style, lightSpeed, lightStyle)
        local options = {
            leaf = leaf, enabled = true,
            speed = battery and (lightSpeed or 1.4) or speed,
            style = battery and lightStyle or style,
        }
        if battery or not spring then options.bezier = "soft"
        else options.spring = spring end
        hl.animation(options)
    end
    animation("global", 3)
    animation("windows", 3, "glide")
    animation("windowsIn", 3, "pop", "popin 84%", 1.6, "popin 94%")
    animation("windowsOut", 1.6, nil, "popin 92%")
    animation("workspaces", 3.4, "glide", "slide", 2)
    animation("layers", 2, nil, "fade")
    animation("fade", 1.8)
    animation("border", 2.2)
end

-- Quickshell applies UPower state on startup, reload and charger changes.
apply(false)
return apply
