--!strict

-- Both bodies go in the spawn menu's Ragdolls, where the other bodies
-- are. Spawn one to pose it, or right-click it to wear it.
local CATEGORY = "Ragdolls"

local BODIES = {
    { name = "Robot", model = "robot" },
    { name = "Open mannequin", model = "open_mannequin" },
}

for _, body in BODIES do
    Spawnlist.add({
        id = body.model,
        category = CATEGORY,
        name = body.name,
        spawns = body.model,
        ragdoll = true,
    })
end

return table.freeze(BODIES)
