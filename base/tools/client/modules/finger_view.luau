--!strict

-- ============================================================
-- The tool gun: your picked hand on your screen
-- ============================================================
-- While Finger is out with a hand picked, the tool's card shows that
-- hand: a row for each finger with a bar for how far it curls and a
-- mark for how far it spreads, the picked finger (or all five)
-- lit, and the last hand shape you put on.
--
-- The server keeps the numbers on the ragdoll ("tools:fingers") and
-- tells your game which hand you picked in values only you see:
-- "fingerPicked" (the side, the finger, the shape) and
-- "fingerRagdoll". Your keys only ask (server/modules/fingers.luau
-- checks and makes each change):
--
--   Up / Down              curl in, or out
--   Left / Right           spread out, or in
--   Page Up / Page Down    the finger before or after
--   Home                   the next hand shape
-- ============================================================

local Shared = require("../../shared/tools")
local Presets = require("../../shared/finger_presets")
local Pad = require("./pad")
local ToolGunFrames = require("./tool_gun_frames")

local WIDTH = 420
local ROW = 24
local PAD = 8
local NAME = 80 -- pixels for the finger's name
local TEXT_SIZE = 16

local BACKGROUND: Color = { r = 0.05, g = 0.06, b = 0.08, a = 0.82 }
local TEXT: Color = { r = 0.85, g = 0.88, b = 0.92, a = 1 }
local DIM: Color = { r = 0.5, g = 0.54, b = 0.6, a = 1 }
local TRACK: Color = { r = 1, g = 1, b = 1, a = 0.12 }
local CURL: Color = { r = 1, g = 0.78, b = 0.25, a = 1 }
local SPREAD: Color = { r = 0.35, g = 0.7, b = 1, a = 1 }

local NAMES = { thumb = "Thumb", index = "Index", middle = "Middle", ring = "Ring", pinky = "Pinky" }

type Picked = { side: string, finger: number, preset: number }

-- ============================================================
-- 1. Reading the values
-- ============================================================

local function pickedNow(): Picked?
    local value = LocalPlayer:getValue("fingerPicked", nil :: JsonValue?) :: any
    if type(value) ~= "table" or type(value.finger) ~= "number" or (value.side ~= "l" and value.side ~= "r") then
        return nil
    end
    return { side = value.side, finger = value.finger, preset = if type(value.preset) == "number" then value.preset else 0 }
end

local function handNow(side: string): Presets.Hand
    local ragdoll = LocalPlayer:getEntity("fingerRagdoll")
    local kept = if ragdoll then ragdoll:getValue("tools:fingers") :: any else nil
    return Presets.handFrom(if type(kept) == "table" then kept[side] else nil)
end

-- ============================================================
-- 2. Drawing the hand
-- ============================================================

local function heightFor(): number
    return PAD * 2 + ROW * (#Presets.FINGERS + 1)
end

local function draw(paint: Painter, width: number, height: number)
    local picked = pickedNow()
    paint:rect({ width = width, height = height, color = BACKGROUND, corners = UI.getTheme().sizes.corner })
    if not picked then
        return
    end
    local hand = handNow(picked.side)
    local preset = Presets.PRESETS[picked.preset]
    local title = `{if picked.side == "l" then "Left" else "Right"} hand{if preset then ` · {preset.name}` else ""}`
    paint:text({ text = title, x = PAD, y = PAD, textSize = TEXT_SIZE, color = TEXT })
    local left, right = NAME + PAD, width - PAD
    local isAll = picked.finger > #Presets.FINGERS
    for index, finger in Presets.FINGERS do
        local y = PAD + ROW * index
        local isLit = isAll or picked.finger == index
        local shape = hand[finger]
        paint:text({ text = NAMES[finger], x = PAD, y = y, textSize = TEXT_SIZE, color = if isLit then TEXT else DIM })
        paint:rect({ x = left, y = y + 6, width = right - left, height = ROW - 12, color = TRACK, corners = UI.getTheme().sizes.smallCorner })
        local share = shape.curl / Presets.CURL_RANGE[2]
        paint:rect({ x = left, y = y + 6, width = (right - left) * share, height = ROW - 12, color = if isLit then CURL else DIM, corners = UI.getTheme().sizes.smallCorner })
        local middle = (left + right) / 2
        local spreadShare = shape.spread / Presets.SPREAD_RANGE[2]
        paint:rect({ x = middle + (right - left) / 2 * spreadShare - 1, y = y + 2, width = 3, height = ROW - 4, color = SPREAD })
    end
end

-- ============================================================
-- 3. Keys
-- ============================================================

local function fingerAction(name: string, key: KeyName, label: string, button: ControllerButton?): InputAction
    local options: InputActionOptions = {
        keys = { key },
        buttons = if button then { button } else nil,
        title = `Finger: {label}`,
        category = "Tool gun",
    }
    return Input.action(`finger_{name}`, options)
end

-- `isOut` and `card` come from client/tools.luau: true while the tool
-- gun is out with Finger picked, and the tool's card this goes in.
local function start(isOut: () -> boolean, card: UIPanel)
    local strip = UI.canvas({
        parent = card,
        width = WIDTH,
        height = heightFor(),
        visible = false,
        everyFrame = true,
        draw = draw,
    })
    -- On a controller: the D-pad, and its second set with LB held for
    -- the rest (modules/pad.luau).
    local KEYS: { { name: string, key: KeyName, label: string, action: string, steps: number, pad: string } } = {
        { name = "curl_in", key = "Up", label = "curl the finger in", action = "curl", steps = 1, pad = "DpadUp" },
        { name = "curl_out", key = "Down", label = "curl the finger out", action = "curl", steps = -1, pad = "DpadDown" },
        { name = "spread_out", key = "Right", label = "spread the finger out", action = "spread", steps = 1, pad = "DpadRight" },
        { name = "spread_in", key = "Left", label = "bring the finger in", action = "spread", steps = -1, pad = "DpadLeft" },
        { name = "previous", key = "PageUp", label = "the finger before", action = "finger", steps = -1, pad = "up" },
        { name = "next", key = "PageDown", label = "the finger after", action = "finger", steps = 1, pad = "down" },
        { name = "preset", key = "Home", label = "the next hand shape", action = "preset", steps = 1, pad = "left" },
    }
    local function isPicked(): boolean
        return isOut() and pickedNow() ~= nil
    end
    for _, entry in KEYS do
        local function act()
            Net.send(Shared.FingerAct, { action = entry.action, steps = entry.steps })
        end
        local slot = if Pad.BUTTONS[entry.pad :: any] then entry.pad :: Pad.Slot else nil
        local button = if slot then nil else entry.pad :: ControllerButton
        fingerAction(entry.name, entry.key, entry.label, button).pressed:connect(function()
            if isPicked() and not Pad.isLayering() then
                act()
            end
        end)
        if slot then
            Pad.layered(`finger_{entry.name}`, slot, isPicked, act)
        end
    end
    -- The strip shows only once a hand is picked: the tool's own name
    -- on the card says what it's for.
    local function everyFrame()
        strip.visible = isOut() and pickedNow() ~= nil
    end
    ToolGunFrames.whileOut(function()
        return Events.Update:connect(everyFrame)
    end)
end

return table.freeze({ start = start })
