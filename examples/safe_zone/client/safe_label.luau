--!strict

-- "Safe zone" at the top of the screen while you stand in a zone the server shared with the tag
-- "safe". Only the shapes are shared, so this asks each zone whether it holds where you are.

local label = UI.label({ anchor = "top_center", offset = { x = 0, y = 24 }, text = "Safe zone", role = "heading", visible = false })

Events.Update:connect(function()
    local isSafe = false
    for _, zone in Zones.withTag("safe") do
        isSafe = isSafe or zone:contains(LocalPlayer.position)
    end
    label.visible = isSafe
end)
