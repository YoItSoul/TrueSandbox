--!strict

-- ============================================================
-- The tool gun's things in the interaction menus
-- ============================================================
-- Remove, Gravity off, and Gravity on, for the interaction menu (G
-- on one thing) and the context menu (C, for many at once). They do
-- what the tool gun's Remove and Physical properties do, without
-- the tool gun out.
--
-- The game checks everything before offering one and again before
-- it runs: you may change the thing (your own, shared with you, or
-- nobody's, never the map or a person), it's in reach, and canRun
-- says yes. Each one goes on your undo list, so Z takes it back.
-- The words are translated on each player's own game (lang/).
-- ============================================================

-- How far away, in meters.
local REACH = 6

-- Gravity off keeps how hard gravity pulled in the same value as
-- the Physical properties tool (server/properties.luau), so either
-- one puts it back.
local OWN_GRAVITY = "tools_own_gravity"

-- Removing saves the object first, so Z brings it back as it was:
-- where it stood, its owner, its values, and its parts.
Interactions.add("remove", {
    text = "Remove",
    order = 100,
    range = REACH,
    run = function(player: ServerPlayer, target: ServerEntity)
        local saved = Entities.save({ target }, { owners = true })
        target:destroy()
        Undo.add(player, {
            text = "Remove",
            undo = function()
                Entities.restore(saved, { owners = true })
            end,
        })
    end,
})

-- Z puts back the gravity and the kept value as they were before.
local function undoableGravity(player: ServerPlayer, target: ServerEntity, text: string): () -> ()
    local scale = target.gravityScale
    local own = target:getValue(OWN_GRAVITY)
    return function()
        Undo.add(player, {
            text = text,
            entities = { target },
            undo = function()
                if not target:isValid() then
                    return
                end
                target.gravityScale = scale
                if own == nil then
                    target:removeValue(OWN_GRAVITY)
                else
                    target:setValue(OWN_GRAVITY, own)
                end
            end,
        })
    end
end

Interactions.add("gravity_off", {
    text = "Gravity off",
    group = "Physics",
    order = 20,
    range = REACH,
    canRun = function(_player: ServerPlayer, target: ServerEntity)
        return target.gravityScale ~= 0
    end,
    run = function(player: ServerPlayer, target: ServerEntity)
        local addUndo = undoableGravity(player, target, "Gravity off")
        if target:getValue(OWN_GRAVITY) == nil then
            target:setValue(OWN_GRAVITY, target.gravityScale)
        end
        target.gravityScale = 0
        addUndo()
    end,
})

Interactions.add("gravity_on", {
    text = "Gravity on",
    group = "Physics",
    order = 20,
    range = REACH,
    canRun = function(_player: ServerPlayer, target: ServerEntity)
        return target.gravityScale == 0
    end,
    run = function(player: ServerPlayer, target: ServerEntity)
        local addUndo = undoableGravity(player, target, "Gravity on")
        local own = target:getValue(OWN_GRAVITY, 1)
        target:removeValue(OWN_GRAVITY)
        target.gravityScale = if type(own) == "number" and own ~= 0 then own else 1
        addUndo()
    end,
})

-- No collide together: everything you picked at once (the context
-- menu, C) passes through each other, and still bumps into
-- everything else. The game runs an interaction once for each thing
-- picked, all in the same tick, so each run puts its thing in that
-- tick's collision group (entity.collisionGroup), named for you and
-- the tick: up to 256 things, with no joints, and saves keep it. A
-- thing is in one group at a time, so one already in another group
-- moves to this one. Each thing's old group goes on your undo list,
-- and the game makes one run's entries one step, so Z puts the whole
-- selection back as it was. It's offered only when two or more
-- things are picked (fewestTargets).
local function togetherGroup(player: ServerPlayer): string
    return `tools_together_{player.id}_{Timers.ticks()}`
end

Interactions.add("no_collide_together", {
    text = "No collide together",
    group = "Physics",
    order = 30,
    range = REACH,
    fewestTargets = 2,
    run = function(player: ServerPlayer, target: ServerEntity)
        local group = togetherGroup(player)
        local before = target.collisionGroup
        target.collisionGroup = group
        Undo.add(player, {
            text = "No collide together",
            entities = { target },
            undo = function()
                if target:isValid() and target.collisionGroup == group then
                    target.collisionGroup = before
                end
            end,
        })
    end,
})
