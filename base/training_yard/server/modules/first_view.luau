--!strict

-- Where the first pile stands (server/layout.luau builds it), and
-- which way a spawn point faces to look at it (server/spawns.luau).
-- Facing is in degrees; 0 looks along -z.

local PILE = vector.create(0, 0, -6)

local function facingToward(x: number, z: number): number
    return math.deg(math.atan2(x - PILE.x, z - PILE.z))
end

return table.freeze({
    PILE = PILE,
    facingToward = facingToward,
})
