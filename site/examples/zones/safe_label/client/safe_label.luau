--!strict

-- "Safe zone" at the top of the screen while you stand in a shared zone tagged "safe", whenever
-- the zone arrived.
local label = UI.label({ anchor = "top_center", offset = { x = 0, y = 32 }, text = "Safe zone", role = "heading", visible = false })

Events.Update:connect(function()
    local isSafe = false
    if LocalPlayer:isValid() then
        for _, zone in Zones.withTag("safe") do
            isSafe = isSafe or zone:contains(LocalPlayer.position)
        end
    end
    label.visible = isSafe
end)
