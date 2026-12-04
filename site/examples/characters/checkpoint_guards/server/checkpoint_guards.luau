--!strict

-- A checkpoint: a gap between two stacks of crates, with a guard on each side. The guards hold
-- pistols and watch the way in. A third guard walks up and down behind them, turning back at
-- each end.
local WAY_IN = vector.create(0, 1.5, 3)

for _, side in { -1, 1 } do
    Entities.spawn("crates:crate_small", vector.create(side * 2, 0.3, -3), { frozen = true })
    Entities.spawn("crates:crate_small", vector.create(side * 2, 0.9, -3), { frozen = true })

    local guard = Characters.spawn(vector.create(side * 1.2, 0, -2.4), { name = "Guard", model = "bodies:robot" })
    guard:equip(guard:giveWeapon("basic_weapons:pistol_basic"))
    guard:lookAt(WAY_IN)
end

local ENDS = { vector.create(-3, 0, -6), vector.create(3, 0, -6) }
local patrol = Characters.spawn(ENDS[1], { name = "Patrol" })
local heading = 2
patrol:moveTo(ENDS[heading])

-- Walking from one end to the other takes about 4 seconds; turn back every 5.
local walking: Connection
walking = Timers.every(5, function()
    if not patrol:isValid() then
        walking:disconnect()
        return
    end
    heading = 3 - heading
    patrol:moveTo(ENDS[heading])
end)
