--!strict

-- ============================================================
-- The hand: snapping a turn
-- ============================================================
-- While you turn a held object with E, holding Shift snaps the turn
-- to 15° steps. Shift is a key on your own game, so your game tells
-- the server when it goes down or up (client/snap.luau), and the
-- server snaps the turn (server/hand.luau, section 4).
-- ============================================================

local SnapTurn: NetDescriptor<{ snapping: boolean }> =
    Net.define("hand_snap_turn", { snapping = "boolean" }, { maxPerSecond = 20 } :: NetOptions)

return SnapTurn
