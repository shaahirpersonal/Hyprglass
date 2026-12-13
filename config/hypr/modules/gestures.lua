hl.config({ gestures = { workspace_swipe_invert = true, workspace_swipe_direction_lock = true } })
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

local function fullscreen(action)
    return function()
        if hl.get_active_window() then
            hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = action }))
        end
    end
end

hl.gesture({ fingers = 3, direction = "up", action = fullscreen("set") })
hl.gesture({ fingers = 3, direction = "down", action = fullscreen("unset") })
