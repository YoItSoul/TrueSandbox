--!strict

-- A compass at the bottom of the screen that says which way you face. Type compass in the
-- game's console to hide it, and again to show it.
local POINTS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

local compass = UI.panel({ anchor = "bottom_center", offset = { x = 0, y = -32 }, box = "card" })
local heading = UI.label({ parent = compass, text = "", role = "heading" })

Events.Update:connect(function()
    local look = LocalPlayer.lookDirection
    local bearing = math.deg(math.atan2(look.x, -look.z)) % 360
    heading.text = `{POINTS[math.round(bearing / 45) % 8 + 1]}  {math.round(bearing)}°`
end)

Console.command("compass", { help = "compass: shows or hides the compass" }, function()
    compass.visible = not compass.visible
end)
