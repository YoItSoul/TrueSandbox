--!strict

-- ============================================================
-- The hand: what your keys do
-- ============================================================
-- While the hand is out, a light card at the bottom of the screen
-- says what it does and what your keys do right now, the same way
-- the tool gun's card does. Each key is drawn as a key cap, written
-- here as [..]:
--
--   Nothing held       -> "Hold [Left click] to pick something up, or
--                          [Right click] to pull it in."
--   Picked up          -> "Let go of [Left click] to drop it, press
--                          [Right click] to freeze it, or hold [E] to
--                          turn it." and, under it, "[Wheel up] pushes
--                          it away and [Wheel down] pulls it closer."
--   Pulled in          -> "[Left click] throws it and [Right click]
--                          drops it." and the same line for the wheel
--
-- The caps come from rich text's <key=action> tag, so they show the
-- keys the player picked in the settings window: someone who moved
-- use to F sees an F cap, and on a controller they're its buttons.
-- With hints off in the game's settings there's no card at all: the
-- slot row already says you're holding the hand, and that's all the
-- card would have left to say.
-- ============================================================

local Hand = require("../shared/hand")
local HandState = require("./modules/hand_state")

-- ============================================================
-- 1. Naming the keys
-- ============================================================
-- <key=fire> draws the fire action's key as a cap, and redraws it
-- by itself when the player moves the key or switches device. An
-- action with no key on this device would draw nothing, so its name
-- stands in instead.

local FIRE, AIM, USE = Input.action("fire"), Input.action("aim"), Input.action("use")
local PUSH_AWAY, PULL_CLOSER =
    Input.action("hand_push_away"), Input.action("hand_pull_closer")

local function keyCap(action: InputAction): string
    return if action.keyText then `<key={action.name}>` else action.name
end

-- ============================================================
-- 2. What to say in each mode
-- ============================================================
-- One line about what the hand is doing, then the keys, like the
-- tool gun's "Click two objects to lock them together" over
-- "R picks the next tool, E opens the tool menu". "reaching" means left click is
-- held but nothing is caught yet, so it reads like "empty".

local function hintFor(mode: string): string
    local fire, aim, use = keyCap(FIRE), keyCap(AIM), keyCap(USE)
    local away, closer = keyCap(PUSH_AWAY), keyCap(PULL_CLOSER)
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
-- catches the pointer (clickThrough). The hint is a rich label, so
-- it can draw the key caps.

local card = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = -32 },
    box = "card",
    gap = 2,
    clickThrough = true,
    visible = false,
})
UI.label({ parent = card, text = Hand.title, role = "heading" })
local hintLabel = UI.label({ parent = card, text = "", rich = true, role = "small" })

-- ============================================================
-- 4. Keeping it up to date
-- ============================================================
-- The mode is checked every frame, but the words only change when
-- the mode does. The caps redraw themselves, but whether an action
-- has a key at all can change in the settings window or with a new
-- device, so the words are written again when the window closes and
-- when the player picks up a controller or goes back to the keyboard.
-- The hints switch is read again when the window closes too.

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
