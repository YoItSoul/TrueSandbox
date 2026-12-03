--!strict

-- A shelf of two crates welded out from a frozen post, holding about 60 kg,
-- and a crate dropped on it every two seconds until it snaps. Shows a
-- joint's strength, reading what it carries (load), and hearing when it
-- breaks (Events.JointBroken).

local SHELF_STRENGTH = 60 -- kilograms
local DROP_SECONDS = 2
local NEAR_SNAPPING = 0.8 -- of the strength
local POST_AT = vector.create(0, 3, -6)

-- The post and the dropped crates are tagged, so tests (tests/shelf.luau)
-- and other mods can find them.
local post = Entities.spawn("crate_large", POST_AT, { frozen = true, tags = { "post" } })
local inner = Entities.spawn("crate_small", POST_AT + vector.create(0.75, 0, 0))
local outer = Entities.spawn("crate_small", POST_AT + vector.create(1.25, 0, 0))
local shelf: { ServerJoint } = {
    Physics.weld(post, inner, { strength = SHELF_STRENGTH }),
    Physics.weld(inner, outer, { strength = SHELF_STRENGTH }),
}

local function isPartOfTheShelf(joint: ServerJoint): boolean
    for _, part in shelf do
        if part.id == joint.id then
            return true
        end
    end
    return false
end

-- Each weld creaks once when it gets close to its strength.
local creaking: { [number]: boolean } = {}
Events.FixedUpdate:connect(function()
    for _, joint in shelf do
        local isClose = joint:isValid() and (joint.load or 0) > SHELF_STRENGTH * NEAR_SNAPPING
        if isClose and not creaking[joint.id] then
            Log.info(`The shelf creaks: one weld holds {math.round(joint.load or 0)} kg`)
        end
        creaking[joint.id] = isClose
    end
end)

local dropping = Timers.every(DROP_SECONDS, function()
    Entities.spawn("crate_small", POST_AT + vector.create(1, 1.2, 0), { tags = { "dropped" } })
end)

Events.JointBroken:connect(function(broken)
    if isPartOfTheShelf(broken.joint) and broken.reason == "overload" then
        Log.info("The shelf snapped.")
        dropping:disconnect()
    end
end)
