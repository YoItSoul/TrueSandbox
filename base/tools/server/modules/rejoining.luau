--!strict

-- ============================================================
-- The tool gun: cutting joints, and putting them back
-- ============================================================
-- Unjoin cuts every joint holding a thing, and Remove takes a thing
-- away with its joints. Both go on your undo list, and undo puts the
-- joints back exactly as they were: Physics.saveJoint writes each one
-- down (its kind, pivot, axis, and strength, in its first thing's own
-- space) before it's cut, and Physics.restoreJoint makes it again
-- between the same two things, first and second in the same order. A
-- joint whose other thing is gone by then stays gone.
--
-- The context menu (C) runs Remove or Unjoin once for each thing in
-- a selection, all in the same tick, so those runs share one step on
-- the undo list. Undo brings every removed thing back first, then
-- remakes the joints, so things removed together are joined to each
-- other again too.
-- ============================================================

type Cut = { first: Entity, second: Entity, saved: SavedJoint }
type Removed = { old: ServerEntity, saved: SavedEntities }
type Step = { tick: number, text: string, removed: { Removed }, cuts: { Cut } }

local steps: { [ServerPlayer]: Step } = {}

local function cutAll(object: ServerEntity, into: { Cut })
    for _, joint in Physics.jointsOf(object) do
        table.insert(into, { first = joint.first, second = joint.second, saved = Physics.saveJoint(joint) })
        joint:destroy()
    end
end

-- A thing as it is now: the one that came back, for a removed one.
local function now(thing: Entity, backs: { [Entity]: ServerEntity }): Entity
    return backs[thing] or thing
end

local function putBack(step: Step)
    local backs: { [Entity]: ServerEntity } = {}
    for _, removed in step.removed do
        local back = Entities.restore(removed.saved, { owners = true }).entities[1]
        if back then
            backs[removed.old] = back
        end
    end
    for _, cut in step.cuts do
        local first, second = now(cut.first, backs), now(cut.second, backs)
        if first:isValid() and second:isValid() then
            pcall(Physics.restoreJoint, first :: ServerEntity, second :: ServerEntity, cut.saved)
        end
    end
end

-- This tick's step for the player, made and put on their undo list
-- the first time.
local function stepOf(player: ServerPlayer, text: string): Step
    local tick = Timers.ticks()
    local step = steps[player]
    if step and step.tick == tick and step.text == text then
        return step
    end
    local fresh: Step = { tick = tick, text = text, removed = {}, cuts = {} }
    steps[player] = fresh
    Undo.add(player, {
        text = text,
        undo = function()
            putBack(fresh)
        end,
    })
    return fresh
end

local function unjoin(player: ServerPlayer, object: ServerEntity)
    if #Physics.jointsOf(object) > 0 then
        cutAll(object, stepOf(player, "Unjoin").cuts)
    end
end

-- Saved first, so undo brings it back as it was: where it stood, its
-- owner, its values, and its parts.
local function remove(player: ServerPlayer, object: ServerEntity, text: string)
    local step = stepOf(player, text)
    table.insert(step.removed, { old = object, saved = Entities.save({ object }, { owners = true }) })
    cutAll(object, step.cuts)
    object:destroy()
end

Events.PlayerLeft:connect(function(player)
    steps[player] = nil
end)

return table.freeze({ unjoin = unjoin, remove = remove })
