--!strict

-- ============================================================
-- The hand: Shift snaps a turn
-- ============================================================
-- Holding Shift while you turn a held object with E snaps its turn
-- to 15° steps. This only tells the server when Shift goes down or
-- up; the server decides (shared/snap.luau).
-- ============================================================

local SnapTurn = require("../shared/snap")

local SNAP = Input.action("hand_snap_turn", {
    keys = { "Shift" },
    buttons = { "LeftStick" },
    title = "Hand: hold while turning to snap to 15°",
    category = "Weapons",
})

SNAP.pressed:connect(function()
    Net.send(SnapTurn, { snapping = true })
end)

SNAP.released:connect(function()
    Net.send(SnapTurn, { snapping = false })
end)
