--!strict

-- Three lines out of everything in the pile of crates, showing which way it's turned:
-- red is its right, green its up, and blue its back.
local PILE = vector.create(0, 1, -6)
local AXES = {
    { direction = vector.create(1, 0, 0), color = Color.new(1, 0.25, 0.25) },
    { direction = vector.create(0, 1, 0), color = Color.new(0.3, 1, 0.4) },
    { direction = vector.create(0, 0, 1), color = Color.new(0.3, 0.5, 1) },
}

Events.Update:connect(function()
    for _, thing in Entities.inRadius(PILE, 1.5) do
        for _, axis in AXES do
            local tip = thing.position + thing:toWorldDirection(axis.direction) * 0.4
            Lines.draw(thing.position, tip, { color = axis.color, width = 0.02, onTop = true })
        end
    end
end)
