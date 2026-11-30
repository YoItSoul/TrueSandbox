--!strict

-- Draws the gate's edges every frame, in place of the game's own wall (the server made it with
-- drawn = false): red while it's shut for you, green once it's open.
local SHUT: LineOptions = { color = Color.new(1, 0.25, 0.2), width = 0.04 }
local OPEN: LineOptions = { color = Color.new(0.3, 1, 0.5), width = 0.04 }
local SIDES = { -1, 1 }

local function corner(zone: Zone, x: number, y: number, z: number): vector
    return zone.position + vector.create(x, y, z) * zone.size / 2
end

Events.Update:connect(function()
    for _, gate in Zones.withTag("gate") do
        local edge = if gate:isOpenFor(LocalPlayer) then OPEN else SHUT
        for _, a in SIDES do
            for _, b in SIDES do
                Lines.draw(corner(gate, -1, a, b), corner(gate, 1, a, b), edge)
                Lines.draw(corner(gate, a, -1, b), corner(gate, a, 1, b), edge)
                Lines.draw(corner(gate, a, b, -1), corner(gate, a, b, 1), edge)
            end
        end
    end
end)
