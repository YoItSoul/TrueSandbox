--!strict

-- ============================================================
-- The tool gun: the picked face on your screen
-- ============================================================
-- While Face is out with a face picked, the tool's card shows its
-- rows (the jaw, the eyelids, and each shape key) with a bar for how
-- far each is set, the picked row lit, where the eyes look, and the
-- last expression you put on. The server sends it all in a value
-- only you see, "faceShown" (server/modules/faces.luau). Your keys
-- only ask:
--
--   Up / Down              raise or lower the picked row
--   Page Up / Page Down    the row before or after
--   Home                   the next expression
--   End                    the eyes look ahead again
-- ============================================================

local Shared = require("../../shared/tools")
local Pad = require("./pad")
local ToolGunFrames = require("./tool_gun_frames")

local WIDTH = 420
local ROW = 24
local PAD = 8
local NAME = 150 -- pixels for a row's name
local MOST_ROWS = 10
local TEXT_SIZE = 16

local BACKGROUND: Color = { r = 0.05, g = 0.06, b = 0.08, a = 0.82 }
local TEXT: Color = { r = 0.85, g = 0.88, b = 0.92, a = 1 }
local DIM: Color = { r = 0.5, g = 0.54, b = 0.6, a = 1 }
local TRACK: Color = { r = 1, g = 1, b = 1, a = 0.12 }
local FILL: Color = { r = 1, g = 0.78, b = 0.25, a = 1 }

type Shown = { rows: { { name: string, value: number } }, picked: number, preset: string?, eyes: string }

local function shownNow(): Shown?
    local value = LocalPlayer:getValue("faceShown", nil :: JsonValue?) :: any
    if type(value) ~= "table" or type(value.rows) ~= "table" then
        return nil
    end
    local rows = {}
    for _, row in value.rows do
        if type(row) == "table" and type(row.name) == "string" and type(row.value) == "number" then
            table.insert(rows, { name = row.name, value = row.value })
        end
    end
    return {
        rows = rows,
        picked = if type(value.picked) == "number" then value.picked else 1,
        preset = if type(value.preset) == "string" then value.preset else nil,
        eyes = if type(value.eyes) == "string" then value.eyes else "",
    }
end

-- Rows past MOST_ROWS scroll, so the picked one is always shown.
local function firstShown(shown: Shown): number
    return math.clamp(shown.picked - MOST_ROWS + 1, 1, math.max(#shown.rows - MOST_ROWS + 1, 1))
end

local function heightFor(shown: Shown?): number
    local rows = if shown then math.min(#shown.rows, MOST_ROWS) else 0
    return PAD * 2 + ROW * (rows + 1)
end

local function draw(paint: Painter, width: number, height: number)
    local shown = shownNow()
    paint:rect({ width = width, height = height, color = BACKGROUND, corners = UI.getTheme().sizes.corner })
    if not shown then
        return
    end
    local title = if shown.preset then `{shown.preset} · {shown.eyes}` else shown.eyes
    paint:text({ text = title, x = PAD, y = PAD, textSize = TEXT_SIZE, color = TEXT })
    local first = firstShown(shown)
    local left, right = NAME + PAD, width - PAD
    for index = first, math.min(#shown.rows, first + MOST_ROWS - 1) do
        local row = shown.rows[index]
        local y = PAD + ROW * (index - first + 1)
        local isLit = index == shown.picked
        paint:text({ text = row.name, x = PAD, y = y, width = NAME - PAD, textSize = TEXT_SIZE, color = if isLit then TEXT else DIM })
        paint:rect({ x = left, y = y + 6, width = right - left, height = ROW - 12, color = TRACK, corners = UI.getTheme().sizes.smallCorner })
        paint:rect({ x = left, y = y + 6, width = (right - left) * math.clamp(row.value, 0, 1), height = ROW - 12, color = if isLit then FILL else DIM, corners = UI.getTheme().sizes.smallCorner })
    end
end

local function faceAction(name: string, key: KeyName, label: string, button: ControllerButton?): InputAction
    local options: InputActionOptions = {
        keys = { key },
        buttons = if button then { button } else nil,
        title = `Face: {label}`,
        category = "Tool gun",
    }
    return Input.action(`face_{name}`, options)
end

-- `isOut` and `card` come from client/tools.luau: true while the tool
-- gun is out with Face picked, and the tool's card this goes in.
local function start(isOut: () -> boolean, card: UIPanel)
    local strip = UI.canvas({
        parent = card,
        width = WIDTH,
        height = heightFor(nil),
        visible = false,
        everyFrame = true,
        draw = draw,
    })
    -- On a controller: the D-pad, and its second set with LB held for
    -- the rest (modules/pad.luau).
    local KEYS: { { name: string, key: KeyName, label: string, action: string, steps: number, pad: string } } = {
        { name = "raise", key = "Up", label = "raise the picked row", action = "adjust", steps = 1, pad = "DpadUp" },
        { name = "lower", key = "Down", label = "lower the picked row", action = "adjust", steps = -1, pad = "DpadDown" },
        { name = "previous", key = "PageUp", label = "the row before", action = "row", steps = -1, pad = "up" },
        { name = "next", key = "PageDown", label = "the row after", action = "row", steps = 1, pad = "down" },
        { name = "preset", key = "Home", label = "the next expression", action = "preset", steps = 1, pad = "left" },
        { name = "ahead", key = "End", label = "the eyes look ahead", action = "ahead", steps = 1, pad = "right" },
    }
    local function isPicked(): boolean
        return isOut() and shownNow() ~= nil
    end
    for _, entry in KEYS do
        local function act()
            Net.send(Shared.FaceAct, { action = entry.action, steps = entry.steps })
        end
        local slot = if Pad.BUTTONS[entry.pad :: any] then entry.pad :: Pad.Slot else nil
        local button = if slot then nil else entry.pad :: ControllerButton
        faceAction(entry.name, entry.key, entry.label, button).pressed:connect(function()
            if isPicked() and not Pad.isLayering() then
                act()
            end
        end)
        if slot then
            Pad.layered(`face_{entry.name}`, slot, isPicked, act)
        end
    end
    -- The strip shows only once a face is picked: the tool's own name
    -- on the card says what it's for.
    local function everyFrame()
        local out = isOut() and shownNow() ~= nil
        strip.visible = out
        if out then
            strip.height = heightFor(shownNow())
        end
    end
    ToolGunFrames.whileOut(function()
        return Events.Update:connect(everyFrame)
    end)
end

return table.freeze({ start = start })
