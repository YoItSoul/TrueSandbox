--!strict

-- ============================================================
-- The duplicator: what a copy takes
-- ============================================================
-- A right click on any part of a build copies it and everything
-- joined to it: welded, roped, hinged, on a ball joint, a slider, a
-- spring, or attached (entity:attachTo). That's how you choose what's
-- in a copy, by joining it, the way builds work anyway.
--
-- It only takes what you may change (entity:allows): something of
-- someone else's that's joined on is left out, and the copy doesn't go
-- on through it. People and characters are never copied.
-- ============================================================

export type Copy = {
    saved: SavedEntities,
    name: string, -- "" until it's saved or opened from a file
    things: number,
    joints: number,
    fromFile: boolean,
}

-- ============================================================
-- 1. Finding everything joined
-- ============================================================

-- Everything one joint or attachment away from `thing`.
local function neighboursOf(thing: ServerEntity): { ServerEntity }
    local found: { ServerEntity } = {}
    for _, joint in Physics.jointsOf(thing) do
        for _, other in { joint.first, joint.second } do
            local entity = Entities.get(other.id)
            if entity and entity.id ~= thing.id then
                table.insert(found, entity)
            end
        end
    end
    local holder = thing.attachedTo
    local held = if holder then Entities.get((holder :: any).id) else nil
    if held then
        table.insert(found, held)
    end
    for _, hung in Entities.attachedTo(thing) do
        table.insert(found, hung)
    end
    return found
end

local function mayCopy(player: ServerPlayer, thing: ServerEntity): boolean
    return thing:isValid() and Entities.personOf(thing) == nil and thing:allows(player)
end

-- Everything joined to `start` that `player` may copy, up to `most`
-- things, how many joined things were left out, and whether there was
-- more than `most`.
local function gather(player: ServerPlayer, start: { ServerEntity }, most: number): ({ ServerEntity }, number, boolean)
    local seen: { [number]: boolean } = {}
    local things: { ServerEntity } = {}
    local leftOut = 0
    local waiting = table.clone(start)
    while #waiting > 0 and #things < most do
        local thing = table.remove(waiting) :: ServerEntity
        if seen[thing.id] then
            continue
        end
        seen[thing.id] = true
        if not mayCopy(player, thing) then
            leftOut += 1
            continue
        end
        table.insert(things, thing)
        for _, next in neighboursOf(thing) do
            table.insert(waiting, next)
        end
    end
    return things, leftOut, #waiting > 0
end

-- ============================================================
-- 2. The copy's origin
-- ============================================================
-- The middle of the things, at the bottom of the lowest, so a paste
-- stands on whatever you aim at.

local SIGNS = { -1, 1 }

local function bottomOf(thing: ServerEntity): number
    local bounds = thing.bounds
    local half = bounds.size / 2
    local lowest = math.huge
    for _, x in SIGNS do
        for _, y in SIGNS do
            for _, z in SIGNS do
                lowest = math.min(lowest, thing:toWorld(bounds.center + vector.create(half.x * x, half.y * y, half.z * z)).y)
            end
        end
    end
    return lowest
end

local function originOf(things: { ServerEntity }): vector
    local sum = vector.zero
    local bottom = math.huge
    for _, thing in things do
        sum += thing.position
        bottom = math.min(bottom, bottomOf(thing))
    end
    local middle = sum / #things
    return vector.create(middle.x, bottom, middle.z)
end

-- ============================================================
-- 3. Making the copy
-- ============================================================

local function make(things: { ServerEntity }): Copy
    local saved = Entities.save(things, { origin = originOf(things) })
    return { saved = saved, name = "", things = #saved.entities, joints = #(saved.joints or {}), fromFile = false }
end

-- "2 things, 1 joint"
local function describe(things: number, joints: number): string
    local thingWord = if things == 1 then "thing" else "things"
    local jointWord = if joints == 1 then "joint" else "joints"
    return `{things} {thingWord}, {joints} {jointWord}`
end

-- A file can hold anything, so a point that isn't a list of numbers
-- counts as the origin.
local function vectorOf(list: { number }?): vector
    local numbers: any = if type(list) == "table" then list else {}
    local function at(index: number): number
        local value = numbers[index]
        return if type(value) == "number" then value else 0
    end
    return vector.create(at(1), at(2), at(3))
end

-- What the ghost is drawn from: each thing's model, place, and turn.
local function ghostOf(copy: Copy): ({ string }, { vector }, { vector })
    local models, offsets, rotations = {}, {}, {}
    for _, record in copy.saved.entities do
        table.insert(models, record.model)
        table.insert(offsets, vectorOf(record.position))
        table.insert(rotations, vectorOf(record.rotation))
    end
    return models, offsets, rotations
end

return table.freeze({
    gather = gather,
    make = make,
    describe = describe,
    vectorOf = vectorOf,
    ghostOf = ghostOf,
})
