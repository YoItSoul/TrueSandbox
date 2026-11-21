--!strict

-- ============================================================
-- The hand: the wheel message
-- ============================================================
-- While you hold something, the mouse wheel moves it away from
-- you or toward you. Your game only ever asks: it says how many
-- notches the wheel turned since the last physics step, and the
-- server decides what that does (server/hand.luau).
--
-- A positive number pushes the object away and a negative one
-- pulls it closer.
-- ============================================================

local WheelTurned: EventDescriptor<{ notches: number }> =
    Net.define("hand_wheel_turned", { notches = "number" })

return WheelTurned
