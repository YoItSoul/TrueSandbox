--!strict

-- ============================================================
-- Traitor: where gear goes when you use it
-- ============================================================
-- The wall charge, the decoy, and the med kit are tools you take out
-- and click with. This file works out where each one ends up. It's
-- shared so the server and your own game agree: your game shows a
-- see-through copy on that spot (client/gear_tools.luau), and the
-- server puts the real one there. The server never takes your game's
-- word for it, though. It works the spot out again from where it
-- knows you're looking.
-- ============================================================

-- ============================================================
-- 1. The tools that put something down
-- ============================================================
-- `model` is what's put down (and what you hold). `sticks` means it
-- sticks to whatever you look at; otherwise it's set on the floor.
-- `lift` is half its height, so it sits on the floor, not in it.

export type Placed = { model: string, sticks: boolean, lift: number }

local PLACED: { [string]: Placed } = {
    wall_charge = { model = "basic_weapons:grenade_basic", sticks = true, lift = 0 },
    decoy = { model = "true:cardboard_box", sticks = false, lift = 0.18 },
    med_kit = { model = "crates:crate_small", sticks = false, lift = 0.26 },
}

-- ============================================================
-- 2. Finding the spot
-- ============================================================
-- Meters. Your arm reaches 3 m. A charge sits a hair off the wall so
-- it doesn't sink in. A surface counts as floor when it faces mostly
-- up.

local REACH = 3
local SURFACE_GAP = 0.04
local FLOOR_FACING_UP = 0.7
local STEP_AHEAD = 0.8
local FLOOR_SEARCH = 3
local DOWN = vector.create(0, -1, 0)
local UP = vector.create(0, 1, 0)

-- What the person looks at within reach. Other players don't count:
-- a charge can't be stuck on someone.
local function aimedSurface(person: Player): RaycastHit<Entity>?
    local look: RaycastOptions = { range = REACH, ignore = { person } }
    local hit = Physics.raycast(person.eyePosition, person.lookDirection, look)
    if hit and hit.entity and Players.fromEntity(hit.entity) then
        return nil
    end
    return hit
end

-- The floor a step in front of the person, or under their feet.
local function floorAhead(person: Player): vector
    local ahead = person.lookDirection
    local above = person.position + vector.create(ahead.x * STEP_AHEAD, 1, ahead.z * STEP_AHEAD)
    local floor = Physics.raycast(above, DOWN, { range = FLOOR_SEARCH, ignore = { person } })
    return if floor then floor.point else person.position
end

local function stuckSpot(person: Player): vector?
    local surface = aimedSurface(person)
    return if surface then surface.point + surface.normal * SURFACE_GAP else nil
end

-- The floor you look at when it's in reach; anywhere else, the floor
-- right in front of you. So setting something down never fails.
local function setDownSpot(person: Player, lift: number): vector
    local surface = aimedSurface(person)
    local isFloor = surface ~= nil and surface.normal.y > FLOOR_FACING_UP
    local floor = if surface and isFloor then surface.point else floorAhead(person)
    return floor + UP * lift
end

-- Where the tool named `tool` would go now, or nil when there's no
-- spot (a wall charge with nothing close enough to stick to).
local function spotFor(tool: string, person: Player): vector?
    local placed = PLACED[tool]
    if not placed then
        return nil
    end
    return if placed.sticks then stuckSpot(person) else setDownSpot(person, placed.lift)
end

return table.freeze({
    PLACED = table.freeze(PLACED),
    spotFor = spotFor,
    -- What a wall charge's user is told when there's nothing to stick it to.
    OUT_OF_REACH = "Get closer to a wall or the floor",
})
