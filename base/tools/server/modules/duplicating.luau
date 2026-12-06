--!strict

-- ============================================================
-- The tool gun: Duplicate and Paste
-- ============================================================
-- Duplicate is an interaction, in the context menu (C) for a
-- selection and the interaction menu (G) for one thing. The game
-- runs it once for each thing picked, all in the same tick, so each
-- run adds its thing to that tick's copy, and a timer saves them all
-- together (Entities.save): welds, ropes, hinges, and every other
-- joint between them, their parts, colors, lights, and values.
--
-- The tool gun then picks Paste, and your game shows the copy as a
-- ghost where you aim (client/modules/paste_view.luau). A left click
-- with Paste puts a copy down there (Entities.restore), as yours,
-- with its own collision groups, as one step on your undo list. You
-- can put down as many copies as you like. A right click puts the
-- copy away.
--
-- Paste is defined with Tools.define (shared/tools.luau), so
-- Tools.use runs it: a game mode can say no with Tools.onCheck, the
-- same as for any tool. And only things you may change are offered
-- Duplicate, so you can't copy someone else's build.
-- ============================================================

local Shared = require("../../shared/tools")

local MOST_THINGS = 64
local PASTE_SECONDS = 0.5 -- between copies

type Copying = { tick: number, things: { ServerEntity } }

local copying: { [ServerPlayer]: Copying } = {}
local copies: { [ServerPlayer]: SavedEntities } = {}
local lastPasted: { [ServerPlayer]: number } = {}

-- ============================================================
-- 1. The copy's origin
-- ============================================================
-- The middle of the things, at the bottom of the lowest, so the copy
-- stands on whatever you aim at. The same point goes to Entities.save
-- and into the ghost's offsets, so the two line up.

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
-- 2. Copying
-- ============================================================

local function sendGhost(player: ServerPlayer, things: { ServerEntity }, origin: vector)
    local models: { string }, offsets: { vector }, rotations: { vector } = {}, {}, {}
    for _, thing in things do
        table.insert(models, thing.model)
        table.insert(offsets, thing.position - origin)
        table.insert(rotations, thing.rotation)
    end
    Net.sendTo(Shared.PasteGhost, player, { models = models, offsets = offsets, rotations = rotations })
end

local function finishCopy(player: ServerPlayer, pickPaste: (ServerPlayer) -> ())
    local batch = copying[player]
    copying[player] = nil
    if not batch or not player:isValid() then
        return
    end
    local things = {}
    for _, thing in batch.things do
        if thing:isValid() then
            table.insert(things, thing)
        end
    end
    if #things == 0 then
        return
    end
    local origin = originOf(things)
    copies[player] = Entities.save(things, { origin = origin })
    sendGhost(player, things, origin)
    pickPaste(player)
end

local function copy(player: ServerPlayer, target: ServerEntity, pickPaste: (ServerPlayer) -> ())
    local now = Timers.ticks()
    local batch = copying[player]
    if not batch or batch.tick ~= now then
        batch = { tick = now, things = {} }
        copying[player] = batch
        Timers.after(0, function()
            finishCopy(player, pickPaste)
        end)
    end
    if #batch.things < MOST_THINGS then
        table.insert(batch.things, target)
    end
end

-- ============================================================
-- 3. Pasting
-- ============================================================

local function putAway(player: ServerPlayer)
    copies[player] = nil
    local none: { string }, nowhere: { vector } = {}, {}
    Net.sendTo(Shared.PasteGhost, player, { models = none, offsets = nowhere, rotations = nowhere })
end

-- "1 thing wasn't allowed here." or "3 things weren't allowed here."
local function leftOut(count: number): string
    if count == 1 then
        return "1 thing wasn't allowed here."
    end
    return `{count} things weren't allowed here.`
end

local function paste(player: ServerPlayer, catch: ToolCatch)
    local saved = copies[player]
    local now = Timers.now()
    if not saved or now - (lastPasted[player] or -math.huge) < PASTE_SECONDS then
        return
    end
    lastPasted[player] = now
    local result = Entities.restore(saved, { position = catch.point, owner = player, freshGroups = true })
    if result.problem then
        Messages.post("chat:tell", { matchId = player.matchId, text = result.problem })
        return
    end
    -- The server's spawn rules (Events.SpawnRequested) hear about each
    -- thing a paste puts down, and may leave some out, like past a
    -- prop limit: the player is told how many.
    if result.skipped > 0 then
        Messages.post("chat:tell", { matchId = player.matchId, text = leftOut(result.skipped) })
    end
    local made = result.entities
    if #made == 0 then
        return
    end
    Undo.add(player, {
        text = "Paste",
        entities = made,
        undo = function()
            for _, thing in made do
                if thing:isValid() and thing:allows(player) then
                    thing:destroy()
                end
            end
        end,
    })
end

-- ============================================================
-- 4. Hooking it up
-- ============================================================
-- `pickPaste` comes from server/tools.luau: it picks Paste in your
-- tool gun and takes the tool gun out.

local function start(reach: number, pickPaste: (ServerPlayer) -> ())
    Interactions.add("duplicate", {
        text = "Duplicate",
        group = "Building",
        order = 40,
        range = reach,
        run = function(player: ServerPlayer, target: ServerEntity)
            copy(player, target, pickPaste)
        end,
    })
    Tools.onUse("paste", function(player, catches)
        paste(player, catches[1])
    end)
    Tools.onRightUse("paste", function(player)
        putAway(player)
    end)
    Events.PlayerLeft:connect(function(player)
        copying[player] = nil
        copies[player] = nil
        lastPasted[player] = nil
    end)
end

return table.freeze({ start = start })
