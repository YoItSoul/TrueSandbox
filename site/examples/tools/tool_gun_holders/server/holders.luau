--!strict

-- Two people hold Base's tool gun, turned a little toward the camera:
-- a mannequin on the left, a robot on the right.
local function holder(x: number, body: string?)
    local person = Characters.spawn(vector.create(x, 0, -2.6), { name = "Builder", model = body })
    person:lookAt(vector.create(x * 0.3 - 1.2, 1.3, 0))
    person:equip(person:giveWeapon("tools:tool_gun"))
end

holder(-0.6, nil)
holder(0.6, "bodies:robot")
