--!strict

-- ============================================================
-- The tool gun: your timeline on your screen
-- ============================================================
-- The server keeps your timeline (server/modules/timelines.luau) and
-- tells your game about it in two values only you can see:
-- "timeline" (its things, each with the seconds of its keys, how
-- long it is, and whether it's playing) and "timelinePlayhead".
--
-- While Timeline is out, a strip in the tool's card at the bottom of
-- the screen, under its hint, shows the seconds, a row for each thing
-- with a dot for each key, and the playhead as an upright line.
--
-- Scrubbing moves the playhead: tap the back or forward key for a
-- small step, or hold it to sweep along at one second a second.
-- Your game only asks; the server checks the time and shows it to
-- everyone on its next tick, and the strip follows the server's
-- playhead, so what you see is what everyone sees.
-- ============================================================

local Shared = require("../../shared/tools")

local STEP = 0.1 -- seconds a tap moves the playhead
local SWEEP = 1 -- seconds the playhead moves in a second while held
local HOLD_BEFORE_SWEEP = 0.3 -- seconds a key is held before it sweeps
local SEND_EVERY = 0.05 -- seconds between requests while sweeping
local SHORTEST = 5 -- seconds the strip always shows
local AFTER_LAST = 1 -- seconds the strip shows past the last key
local MOST_ROWS = 8

local WIDTH = 820
local NAMES = 170 -- pixels for the column of names
local RULER = 28 -- pixels for the seconds along the top
local ROW = 24 -- pixels for each thing's row
local PAD = 8
local DOT = 5
local TEXT_SIZE = 16
local LABEL_ROOM = 24 -- pixels a second's label needs to its right

local BACKGROUND: Color = { r = 0.05, g = 0.06, b = 0.08, a = 0.82 }
local RULE: Color = { r = 1, g = 1, b = 1, a = 0.18 }
local TEXT: Color = { r = 0.85, g = 0.88, b = 0.92, a = 1 }
local KEY: Color = { r = 1, g = 0.78, b = 0.25, a = 1 }
local PLAYHEAD: Color = { r = 1, g = 0.35, b = 0.25, a = 1 }

type Row = { name: string, keys: { number } }
type Shown = { things: { Row }, length: number, playing: boolean }

-- ============================================================
-- 1. Reading the server's values
-- ============================================================

local function shownNow(): Shown
    local value = LocalPlayer:getValue("timeline", {} :: { [string]: JsonValue }) :: any
    local shown: Shown = { things = {}, length = 0, playing = false }
    if type(value) ~= "table" then
        return shown
    end
    shown.length = if type(value.length) == "number" then value.length else 0
    shown.playing = value.playing == true
    if type(value.things) == "table" then
        for _, thing in value.things do
            if type(thing) == "table" and type(thing.name) == "string" and type(thing.keys) == "table" then
                table.insert(shown.things, { name = thing.name, keys = thing.keys })
            end
        end
    end
    return shown
end

local function playheadNow(): number
    local seconds = LocalPlayer:getValue("timelinePlayhead", 0) :: any
    return if type(seconds) == "number" then seconds else 0
end

-- ============================================================
-- 2. Drawing the strip
-- ============================================================

local function heightFor(rows: number): number
    return PAD * 2 + RULER + math.max(rows, 1) * ROW
end

-- Every second has a tick, labelled, or every 5 or 10 on a long
-- timeline so the labels don't crowd.
local function labelEvery(span: number): number
    return if span <= 12 then 1 elseif span <= 60 then 5 else 10
end

local function draw(paint: Painter, width: number, height: number)
    local shown = shownNow()
    local span = math.max(SHORTEST, shown.length + AFTER_LAST)
    local left, right = NAMES, width - PAD
    local function xOf(seconds: number): number
        return left + (right - left) * math.clamp(seconds / span, 0, 1)
    end
    paint:rect({ width = width, height = height, color = BACKGROUND, corners = 6 })
    local every = labelEvery(span)
    for second = 0, math.floor(span), every do
        local x = xOf(second)
        paint:line({ from = { x = x, y = PAD + RULER - 4 }, to = { x = x, y = height - PAD }, color = RULE, width = 1 })
        -- The last label would hang off the right edge, so it's left out.
        if x + LABEL_ROOM <= right then
            paint:text({ text = `{second}`, x = x + 3, y = PAD, textSize = TEXT_SIZE, color = TEXT })
        end
    end
    local state = if shown.playing then "Playing" else "Paused"
    paint:text({ text = `{state} {string.format("%.2f", playheadNow())} s`, x = PAD, y = PAD, textSize = TEXT_SIZE, color = TEXT })
    if #shown.things == 0 then
        paint:text({ text = "Click a thing to put it on the timeline", x = left, y = PAD + RULER, textSize = TEXT_SIZE, color = TEXT })
    end
    for index = 1, math.min(#shown.things, MOST_ROWS) do
        local thing = shown.things[index]
        local y = PAD + RULER + (index - 1) * ROW
        paint:text({ text = thing.name, x = PAD, y = y, width = NAMES - PAD * 2, textSize = TEXT_SIZE, color = TEXT })
        for _, seconds in thing.keys do
            if type(seconds) == "number" then
                paint:circle({ x = xOf(seconds), y = y + ROW / 2, radius = DOT, color = KEY })
            end
        end
    end
    local x = xOf(playheadNow())
    paint:line({ from = { x = x, y = PAD }, to = { x = x, y = height - PAD }, color = PLAYHEAD, width = 2 })
end

-- ============================================================
-- 3. Scrubbing
-- ============================================================

local function scrubAction(name: string, key: KeyName, label: string): InputAction
    local options: InputActionOptions = {
        keys = { key },
        title = `Timeline: {label}`,
        category = "Tool gun",
    }
    return Input.action(`timeline_{name}`, options)
end

local function seek(seconds: number)
    Net.send(Shared.TimelineAct, { action = "seek", seconds = math.max(seconds, 0) })
end

-- `isOut` and `card` come from client/tools.luau: true while the tool
-- gun is out with Timeline picked, and the tool's card the strip goes
-- in.
local function start(isOut: () -> boolean, card: UIPanel)
    local strip = UI.canvas({
        parent = card,
        width = WIDTH,
        height = heightFor(1),
        visible = false,
        everyFrame = true,
        draw = draw,
    })
    local back = scrubAction("back", "Left", "scrub back")
    local forward = scrubAction("forward", "Right", "scrub forward")
    local toStart = scrubAction("start", "Home", "back to the start")
    -- Where we've asked the playhead to go while a key is held, so a
    -- sweep runs on from our own ask, not from the server's last
    -- answer, which is a moment behind.
    local asked = 0
    local held = 0
    local sinceSent = 0
    local function tap(direction: number)
        if isOut() then
            asked = playheadNow() + direction * STEP
            held = 0
            seek(asked)
        end
    end
    back.pressed:connect(function()
        tap(-1)
    end)
    forward.pressed:connect(function()
        tap(1)
    end)
    toStart.pressed:connect(function()
        if isOut() then
            seek(0)
        end
    end)
    Events.Update:connect(function(seconds)
        local out = isOut()
        strip.visible = out
        if not out then
            return
        end
        strip.height = heightFor(math.min(#shownNow().things, MOST_ROWS))
        local direction = (if forward:isDown() then 1 else 0) - (if back:isDown() then 1 else 0)
        if direction == 0 then
            held = 0
            return
        end
        held += seconds
        sinceSent += seconds
        if held < HOLD_BEFORE_SWEEP then
            return
        end
        asked = math.max(asked + direction * SWEEP * seconds, 0)
        if sinceSent >= SEND_EVERY then
            sinceSent = 0
            seek(asked)
        end
    end)
end

return table.freeze({ start = start })
