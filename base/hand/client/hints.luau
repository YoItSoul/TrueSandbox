--!strict

-- ============================================================
-- The hand: what your keys do
-- ============================================================
-- While the hand is out, a light card at the bottom of the screen
-- says what it does and what your keys do right now, the same way
-- the tool gun's card does:
--
--   Nothing held       -> "Hold Left click to pick something up, or
--                          Right click to pull it in."
--   Picked up          -> "Let go of Left click to drop it, press
--                          Right click to freeze it, or hold E to turn
--                          it." and, under it, "Wheel up pushes it away
--                          and Wheel down pulls it closer."
--   Pulled in          -> "Left click throws it and Right click drops
--                          it." and the same line for the wheel
--
-- The keys are the ones the player picked in the settings window,
-- so someone who moved use to F reads "hold F to turn it", and on
-- a controller they're its buttons ("Hold RT to pick something up"). With hints
-- off in the game's settings there's no card at all: the slot row
-- already says you're holding the hand, and that's all the card
-- would have left to say.
-- ============================================================

local Hand = require("../shared/hand")
local HandState = require("./modules/hand_state")

-- ============================================================
-- 1. Naming the keys
-- ============================================================
-- An action's keyText is what to call its key: "Left click", "E",
-- or a controller's "RT", whichever the player plays with. It's nil
-- when the action has no key there, so the action's name stands in.

local FIRE, AIM, USE = Input.action("fire"), Input.action("aim"), Input.action("use")
local PUSH_AWAY, PULL_CLOSER =
    Input.action("hand_push_away"), Input.action("hand_pull_closer")

local function keyWord(action: InputAction): string
    return action.keyText or action.name
end

-- ============================================================
-- 2. What to say in each mode
-- ============================================================
-- One line about what the hand is doing, then the keys, like the
-- tool gun's "Click two objects to lock them together" over
-- "R picks the next tool, E opens the tool menu". "reaching" means left click is
-- held but nothing is caught yet, so it reads like "empty".

local function hintFor(mode: string): string
    local fire, aim, use = keyWord(FIRE), keyWord(AIM), keyWord(USE)
    local away, closer = keyWord(PUSH_AWAY), keyWord(PULL_CLOSER)
    if mode == "pickedUp" then
        return `You're holding it on the beam.\nLet go of {fire} to drop it, press {aim} to freeze it, or hold {use} to turn it.\n{away} pushes it away and {closer} pulls it closer.`
    elseif mode == "pulled" then
        return `You're holding it close.\n{fire} throws it and {aim} drops it.\n{away} pushes it away and {closer} pulls it closer.`
    end
    return `Picks things up from far away, or pulls them in.\nHold {fire} to pick something up, or {aim} to pull it in.`
end

-- ============================================================
-- 3. The card
-- ============================================================
-- The same light card as the tool gun's, in the same place, at
-- the bottom of the screen. Only one of them is ever out. It never
-- catches the pointer (clickThrough).

local card = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = -32 },
    box = "card",
    gap = 2,
    clickThrough = true,
    visible = false,
})
UI.label({ parent = card, text = Hand.title, role = "heading" })
local hintLabel = UI.label({ parent = card, text = "", role = "small" })

-- ============================================================
-- 4. Keeping it up to date
-- ============================================================
-- The mode is checked every frame, but the words only change when
-- the mode does. The player's hints switch and keys can only
-- change in the settings window, so they're read again when it
-- closes, and the keys again when the player picks up a
-- controller or goes back to the keyboard.

local showsHints = Accessibility.current().hints
local shownMode = ""

Events.SettingsClosed:connect(function()
    showsHints = Accessibility.current().hints
    shownMode = ""
end)
Events.InputDeviceChanged:connect(function()
    shownMode = ""
end)

-- Whatever covers the middle of the screen (the pause menu, the
-- scoreboard, a menu) says so with "base:hud_covered"; the card
-- steps aside until it's gone.
local coveredBy: { [string]: boolean } = {}
Messages.listen("base:hud_covered", function(data: any)
    if type(data) == "table" and type(data.by) == "string" then
        coveredBy[data.by] = if data.covered == true then true else nil
    end
end)

Events.Update:connect(function()
    if not LocalPlayer:isValid() then
        return -- Not in the game yet.
    end
    -- In a vehicle's seat the vehicle's card takes this spot. While
    -- you're dead, or a menu has the mouse, the card steps aside.
    local isInTheWay = LocalPlayer.seat ~= nil or not LocalPlayer.isAlive or Input.isMouseFree() or next(coveredBy) ~= nil
    local mode = if showsHints and not isInTheWay then HandState.currentMode() else "away"
    if mode == shownMode then
        return
    end
    shownMode = mode
    card.visible = mode ~= "away"
    if card.visible then
        hintLabel.text = hintFor(mode)
    end
end)
