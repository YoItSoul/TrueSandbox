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
