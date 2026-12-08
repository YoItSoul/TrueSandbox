--!strict

-- ============================================================
-- Emergency lights: your keys
-- ============================================================
-- Keys of our own, so players can move them in their key settings,
-- under Vehicles. Pressed in a vehicle, each asks the server; it only
-- listens to the driver, and tells us why when a mod said no.
--   U  the next stage, and from the last back to off
--   I  the siren's next tone
--   O  hold to wind up the manual siren
--   P  hold for the air horn
-- No controller buttons by default, since a pad's are all taken while
-- driving; players can add some in their settings.
-- ============================================================

local Shared = require("../shared/emergency_lights")

local function seated(): boolean
    return LocalPlayer:isValid() and LocalPlayer.seat ~= nil
end

local PRESSES = {
    { what = "stage", name = "emergency_lights_stage", key = "U", title = "Emergency lights" },
    { what = "tone", name = "emergency_lights_tone", key = "I", title = "Siren tone" },
}

for _, each in PRESSES do
    local action = Input.action(each.name, { keys = { each.key :: KeyName }, title = each.title, category = "Vehicles" })
    action.pressed:connect(function()
        if seated() then
            Net.send(Shared.Ask, { what = each.what })
        end
    end)
end

-- Held keys say "up" only after a "down", so walking around pressing
-- them sends nothing.
local HOLDS = {
    { what = "manual", name = "emergency_lights_manual", key = "O", title = "Manual siren" },
    { what = "horn", name = "emergency_lights_horn", key = "P", title = "Air horn" },
}

for _, each in HOLDS do
    local action = Input.action(each.name, { keys = { each.key :: KeyName }, title = each.title, category = "Vehicles" })
    local isDown = false
    action.pressed:connect(function()
        if seated() then
            isDown = true
            Net.send(Shared.Hold, { what = each.what, down = true })
        end
    end)
    action.released:connect(function()
        if isDown then
            isDown = false
            Net.send(Shared.Hold, { what = each.what, down = false })
        end
    end)
end

Net.listen(Shared.Refused, function(refused)
    Toasts.show(refused.reason)
end)

return {}
