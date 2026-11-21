--!strict

-- ============================================================
-- The hand: the wheel
-- ============================================================
-- While you hold something with the hand, the mouse wheel moves
-- it: wheel up pushes it away, wheel down pulls it closer. On a
-- controller it's the d-pad: up pushes it away, left pulls it
-- closer.
--
-- Your game doesn't move anything. It counts the notches, and once
-- every physics step it tells the server how many there were. The
-- server checks that you're really holding something, and decides
-- how far it goes (server/hand.luau).
--
-- Both are actions of their own, so the player can rebind them in
-- the settings window, or put them on keys instead of the wheel.
-- While you hold something, the game also keeps the wheel (and the
-- next and previous weapon keys) from changing your weapon.
-- ============================================================

local HandState = require("./modules/hand_state")
local WheelTurned = require("../shared/wheel")

-- ============================================================
-- 1. The two actions
-- ============================================================

local PUSH_AWAY = Input.action("hand_push_away", {
    keys = { "WheelUp" },
    buttons = { "DpadUp" },
    label = "Hand: push away",
    category = "Weapons",
})
local PULL_CLOSER = Input.action("hand_pull_closer", {
    keys = { "WheelDown" },
    buttons = { "DpadLeft" },
    label = "Hand: pull closer",
    category = "Weapons",
})

-- ============================================================
-- 2. Counting notches
-- ============================================================
-- A notch only counts while the hand holds something, so the wheel
-- does nothing the rest of the time. The count is sent and cleared
-- on the next physics step.

local notches = 0

local function isHolding(): boolean
    local mode = HandState.currentMode()
    return mode == "pickedUp" or mode == "pulled"
end

PUSH_AWAY.pressed:connect(function()
    if isHolding() then
        notches += 1
    end
end)

PULL_CLOSER.pressed:connect(function()
    if isHolding() then
        notches -= 1
    end
end)

Events.FixedUpdate:connect(function()
    if notches ~= 0 then
        Net.send(WheelTurned, { notches = notches })
        notches = 0
    end
end)
