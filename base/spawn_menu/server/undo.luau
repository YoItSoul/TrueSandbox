--!strict

-- ============================================================
-- Undo
-- ============================================================
-- The game keeps each player's undo list (Undo.add): everything
-- they spawn from the spawn list, and whatever other mods put on
-- it, like the tool gun's welds and balloons. Z takes the newest
-- one back.
--
-- The client only says "undo". It can't name anything, so it can
-- never take back someone else's things.
-- ============================================================

local Shared = require("../shared/undo")

Net.listen(Shared.Undo, function(player)
    Undo.undoLast(player)
end)

-- ============================================================
-- Undoing back to a step
-- ============================================================
-- The "What you've done" list (client/modules/undo_list.luau) asks
-- to undo back to one of the steps it shows, and including it. A
-- player's game sees only their newest SHOWN steps, so the step has
-- to be one of those. Then we undo the newest, one at a time, until
-- that step is gone. If it leaves the list some other way (what it
-- made was destroyed, say), we stop there.

local SHOWN = 10

local function placeOf(player: ServerPlayer, id: number): number?
    for index, entry in Undo.entriesOf(player) do
        if entry.id == id then
            return index
        end
    end
    return nil
end

Net.listen(Shared.UndoTo, function(player, asked)
    local place = placeOf(player, asked.id)
    if not place or place > SHOWN then
        return
    end
    for _ = 1, place do
        if not placeOf(player, asked.id) or not Undo.undoLast(player) then
            return
        end
    end
end)
