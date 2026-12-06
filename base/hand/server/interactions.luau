--!strict

-- ============================================================
-- The hand in the interaction menu: Freeze and Unfreeze
-- ============================================================
-- Hold G on a loose prop (the interaction menu, in Sandbox) and
-- Freeze is in the list; hold G on a frozen one and Unfreeze is.
-- You don't need the hand out for these.
--
-- Interactions.add puts a line in that menu. The server decides
-- everything: the menu only asks, and before anything happens the
-- game checks again that you're alive, still near it, and that
-- canRun still says yes. So a player's game can never freeze
-- something it wasn't offered.
--
-- The words are translated on each player's own game: "Freeze" in
-- lang/de.toml is "Einfrieren", for players who picked German.
-- ============================================================

local Whose = require("./modules/whose")

-- How far away you can freeze something from the menu, in meters.
local REACH = 6

-- Each one goes on your undo list. Freezing a whole selection from
-- the context menu (C) runs once for each thing in the same tick, so
-- those runs share one step: undo puts every one back as it was.
type Batch = { tick: number, text: string, things: { ServerEntity }, wasFrozen: { boolean } }

local batches: { [ServerPlayer]: Batch } = {}

local function undoable(player: ServerPlayer, text: string, target: ServerEntity)
    local now = Timers.ticks()
    local batch = batches[player]
    if batch and batch.tick == now and batch.text == text then
        table.insert(batch.things, target)
        table.insert(batch.wasFrozen, target.frozen)
        return
    end
    local fresh: Batch = { tick = now, text = text, things = { target }, wasFrozen = { target.frozen } }
    batches[player] = fresh
    Undo.add(player, {
        text = text,
        undo = function()
            for index, thing in fresh.things do
                if thing:isValid() then
                    thing.frozen = fresh.wasFrozen[index]
                end
            end
        end,
    })
end

Events.PlayerLeft:connect(function(player)
    batches[player] = nil
end)

-- canRun says whether it's frozen, then whether the player may
-- change the thing, with the same rule as the hand (entity:allows):
-- their own things, things shared with them, and things nobody
-- owns, never people or the map. With anyone = true the game leaves
-- that check to canRun, so on someone else's thing the menu shows
-- the line greyed with why ("That's Alex's.") instead of leaving it
-- out. A game mode that opens everything up with
-- Messages.post("base:protection", { on = false }) opens these up
-- too.

local function mayChange(player: ServerPlayer, target: ServerEntity): (boolean, ...string)
    local refused = Whose.whyNot(player, target)
    if refused then
        return false, refused
    end
    return true
end

Interactions.add("freeze", {
    text = "Freeze",
    group = "Physics",
    order = 10,
    range = REACH,
    anyone = true,
    canRun = function(player: ServerPlayer, target: ServerEntity)
        if target.frozen then
            return false
        end
        return mayChange(player, target)
    end,
    run = function(player: ServerPlayer, target: ServerEntity)
        undoable(player, "Freeze", target)
        target.frozen = true
    end,
})

Interactions.add("unfreeze", {
    text = "Unfreeze",
    group = "Physics",
    order = 10,
    range = REACH,
    anyone = true,
    canRun = function(player: ServerPlayer, target: ServerEntity)
        if not target.frozen then
            return false
        end
        return mayChange(player, target)
    end,
    run = function(player: ServerPlayer, target: ServerEntity)
        undoable(player, "Unfreeze", target)
        target.frozen = false
    end,
})
