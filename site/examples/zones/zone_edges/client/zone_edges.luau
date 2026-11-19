--!strict

-- Draws the edges of every shared zone tagged "safe", every frame.
local EDGE: LineOptions = { color = Color.new(0.3, 1, 0.5), width = 0.03 }
local SIDES = { -1, 1 }

local function corner(zone: Zone, x: number, y: number, z: number): vector
    return zone.position + vector.create(x, y, z) * zone.size / 2
end

Events.Update:connect(function()
    for _, zone in Zones.withTag("safe") do
        for _, a in SIDES do
            for _, b in SIDES do
                Lines.draw(corner(zone, -1, a, b), corner(zone, 1, a, b), EDGE)
                Lines.draw(corner(zone, a, -1, b), corner(zone, a, 1, b), EDGE)
                Lines.draw(corner(zone, a, b, -1), corner(zone, a, b, 1), EDGE)
            end
        end
    end
end)
