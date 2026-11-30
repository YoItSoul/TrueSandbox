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

-- How far away you can freeze something from the menu, in meters.
local REACH = 6

-- Before offering either one, the game checks that the player may
-- change the thing, with the same rule as the hand (entity:allows):
-- their own things, things shared with them, and things nobody
-- owns, never people or the map. A game mode that opens everything
-- up with Messages.post("base:protection", { on = false }) opens
-- these up too. So canRun only has to say whether it's frozen.

Interactions.add("freeze", {
    text = "Freeze",
    group = "Physics",
    order = 10,
    range = REACH,
    canRun = function(_player: ServerPlayer, target: ServerEntity)
        return not target.frozen
    end,
    run = function(_player: ServerPlayer, target: ServerEntity)
        target.frozen = true
    end,
})

Interactions.add("unfreeze", {
    text = "Unfreeze",
    group = "Physics",
    order = 10,
    range = REACH,
    canRun = function(_player: ServerPlayer, target: ServerEntity)
        return target.frozen
    end,
    run = function(_player: ServerPlayer, target: ServerEntity)
        target.frozen = false
    end,
})
