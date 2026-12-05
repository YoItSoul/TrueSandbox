--!strict

-- ============================================================
-- The tool gun: your timeline on your screen
-- ============================================================
-- The server keeps your timeline (server/modules/timelines.luau) and
-- tells your game about it in two values only you can see:
-- "timeline" (its things, each with the seconds and easing of its
-- keys, how long it is, and whether it's playing) and
-- "timelinePlayhead".
--
-- While Timeline is out, a strip in the tool's card at the bottom of
-- the screen, under its hint, shows the seconds, a row for each thing
-- with a mark for each key, and the playhead as an upright line. A
-- key's mark says how it eases into the next: a dot for smooth, a
-- diamond for straight, a square for hold. Keys at the playhead are
-- ringed: they're the ones an edit works on.
--
--   Left / Right   scrub: tap for a small step, hold to sweep along
--                  at one second a second
--   + Shift        drag the keys at the playhead along
--   + Alt          drag copies of them
--   Up / Down      jump to the key before or after
--   Home           back to the start
--   Delete         take the keys at the playhead off
--   End            change how they ease: smooth, straight, hold
--   B              edit the curve of the keys at the playhead: the
--                  first handle, the second, then back to scrubbing;
--                  while editing, the arrows move the handle
--   J              hold the thing you last keyed to what you aim at:
--                  follow it, then aim at it, then neither; aiming
--                  at nothing, it stays where it is
--   O              onion skin for every thing, or just the one
--                  (client/modules/timeline_onion.luau)
--   Page Up/Down   the shot before or after: each shot is a timeline
--                  of its own, and the strip says which one is out
--   Insert         a new shot (an empty one goes away when you
--                  switch off it)
--
-- An edit works on the thing you aim at, if it's on your timeline, or
-- every thing on it if not. Your game only asks; the server checks
-- each request and shows the result to everyone on its next tick, and
-- the strip follows the server's values, so what you see is what
-- everyone sees.
-- ============================================================

local Shared = require("../../shared/tools")

local STEP = 0.1 -- seconds a tap moves the playhead
local SWEEP = 1 -- seconds the playhead moves in a second while held
local HOLD_BEFORE_SWEEP = 0.3 -- seconds a key is held before it sweeps
local SEND_EVERY = 0.05 -- seconds between requests while sweeping
local SHORTEST = 5 -- seconds the strip always shows
local AFTER_LAST = 1 -- seconds the strip shows past the last key
local SAME_KEY = 1 / 120 -- seconds: a key this near the playhead is at it
local MOST_ROWS = 8
local MOST_CLIP_ROWS = 4

local WIDTH = 820
local NAMES = 170 -- pixels for the column of names
local RULER = 28 -- pixels for the seconds along the top
local ROW = 24 -- pixels for each thing's row
local HELP_LINE = 22
local HELP = HELP_LINE * 2 + 4 -- pixels for the two lines of keys along the bottom
local CURVE = 84 -- pixels for the curve of the key at the playhead
local CURVE_BOX = 64 -- the curve's square, in pixels
local CURVE_SAMPLES = 24

-- Which curve handle the arrow keys move: 0 for none (they scrub and
-- jump), 1 or 2. B goes round them.
local editingHandle = 0
local PAD = 8
local DOT = 5
local RING = 8
local TEXT_SIZE = 16
local LABEL_ROOM = 24 -- pixels a second's label needs to its right

local BACKGROUND: Color = { r = 0.05, g = 0.06, b = 0.08, a = 0.82 }
local RULE: Color = { r = 1, g = 1, b = 1, a = 0.18 }
local TEXT: Color = { r = 0.85, g = 0.88, b = 0.92, a = 1 }
local DIM: Color = { r = 0.62, g = 0.66, b = 0.72, a = 1 }
local KEY: Color = { r = 1, g = 0.78, b = 0.25, a = 1 }
local PICKED: Color = { r = 1, g = 1, b = 1, a = 0.9 }
local PLAYHEAD: Color = { r = 1, g = 0.35, b = 0.25, a = 1 }
local CLIP: Color = { r = 0.35, g = 0.7, b = 1, a = 0.8 }

type Row = { name: string, keys: { number }, eases: { string }, handles: { { number } } }
type Clip = { sound: string, start: number, length: number, speaks: boolean }
type Shown = { things: { Row }, audio: { Clip }, length: number, playing: boolean, shot: number, shots: number }

-- ============================================================
-- 1. Reading the server's values
-- ============================================================

local function shownNow(): Shown
    local value = LocalPlayer:getValue("timeline", {} :: { [string]: JsonValue }) :: any
    local shown: Shown = { things = {}, audio = {}, length = 0, playing = false, shot = 1, shots = 1 }
    if type(value) ~= "table" then
        return shown
    end
    shown.length = if type(value.length) == "number" then value.length else 0
    shown.playing = value.playing == true
    shown.shot = if type(value.shot) == "number" then value.shot else 1
    shown.shots = if type(value.shots) == "number" then value.shots else 1
    for _, clip in if type(value.audio) == "table" then value.audio else {} do
        if type(clip) == "table" and type(clip.sound) == "string" and type(clip.start) == "number" and type(clip.length) == "number" then
            table.insert(shown.audio, { sound = clip.sound, start = clip.start, length = clip.length, speaks = clip.speaks == true })
        end
    end
    if type(value.things) ~= "table" then
        return shown
    end
    for _, thing in value.things do
        if type(thing) == "table" and type(thing.name) == "string" and type(thing.keys) == "table" then
            local eases = if type(thing.eases) == "table" then thing.eases else {}
            local handles = if type(thing.handles) == "table" then thing.handles else {}
            table.insert(shown.things, { name = thing.name, keys = thing.keys, eases = eases, handles = handles })
        end
    end
    return shown
end

local function playheadNow(): number
    local seconds = LocalPlayer:getValue("timelinePlayhead", 0) :: any
    return if type(seconds) == "number" then seconds else 0
end

-- The nearest key before (direction -1) or after (1) the playhead,
-- on any thing.
local function keyBeside(direction: number): number?
    local playhead = playheadNow()
    local nearest: number? = nil
    for _, thing in shownNow().things do
        for _, seconds in thing.keys do
            local gap = (seconds - playhead) * direction
            if gap > SAME_KEY and (not nearest or gap < (nearest - playhead) * direction) then
                nearest = seconds
            end
        end
    end
    return nearest
end

-- ============================================================
-- 2. Drawing the strip
-- ============================================================

-- The first key at the playhead, top row first: its easing, and its
-- curve's handles (none for hold).
local function keyAtPlayhead(): (string?, { number }?)
    local playhead = playheadNow()
    for _, thing in shownNow().things do
        for at, seconds in thing.keys do
            if math.abs(seconds - playhead) <= SAME_KEY then
                local handles = thing.handles[at]
                return thing.eases[at], if type(handles) == "table" and #handles == 4 then handles else nil
            end
        end
    end
    return nil, nil
end

local function rowCount(shown: Shown): number
    return math.max(math.min(#shown.things, MOST_ROWS) + math.min(#shown.audio, MOST_CLIP_ROWS), 1)
end

local function heightFor(shown: Shown): number
    local ease = keyAtPlayhead()
    return PAD * 2 + RULER + rowCount(shown) * ROW + HELP + (if ease then CURVE else 0)
end

-- A cubic-bezier curve's point at t, as the server eases by
-- (server/modules/timeline_keys.luau).
local function curvePoint(handles: { number }, t: number): (number, number)
    local u = 1 - t
    local function along(a: number, b: number): number
        return 3 * u * u * t * a + 3 * u * t * t * b + t * t * t
    end
    return along(handles[1], handles[3]), along(handles[2], handles[4])
end

-- The key at the playhead's easing, drawn in a square: from the key at
-- the bottom left to the next at the top right, with its handles.
local function drawCurve(paint: Painter, x: number, y: number, ease: string, handles: { number }?)
    local editing = if editingHandle > 0 then ` · editing handle {editingHandle} with the arrows` else ""
    paint:text({ text = `Easing: {ease}{editing}`, x = x + CURVE_BOX + PAD * 2, y = y + CURVE_BOX / 2 - 8, textSize = TEXT_SIZE - 2, color = TEXT })
    paint:rect({ x = x, y = y, width = CURVE_BOX, height = CURVE_BOX, color = RULE })
    local function at(cx: number, cy: number): Point2
        return { x = x + cx * CURVE_BOX, y = y + CURVE_BOX - cy * CURVE_BOX }
    end
    if not handles then
        paint:line({ from = at(0, 0), to = at(1, 0), color = KEY, width = 2 })
        paint:line({ from = at(1, 0), to = at(1, 1), color = KEY, width = 2 })
        return
    end
    local last = at(0, 0)
    for step = 1, CURVE_SAMPLES do
        local cx, cy = curvePoint(handles, step / CURVE_SAMPLES)
        local point = at(cx, cy)
        paint:line({ from = last, to = point, color = KEY, width = 2 })
        last = point
    end
    for handle = 1, 2 do
        local corner = if handle == 1 then at(0, 0) else at(1, 1)
        local point = at(handles[handle * 2 - 1], handles[handle * 2])
        local color = if editingHandle == handle then PLAYHEAD else PICKED
        paint:line({ from = corner, to = point, color = color, width = 1 })
        paint:circle({ x = point.x, y = point.y, radius = 4, color = color })
    end
end

-- Every second has a tick, labelled, or every 5 or 10 on a long
-- timeline so the labels don't crowd.
local function labelEvery(span: number): number
    return if span <= 12 then 1 elseif span <= 60 then 5 else 10
end

-- A key's mark, by how it eases into the next: a dot for smooth, a
-- diamond for straight, a square for hold, a triangle for a curve.
local function drawKey(paint: Painter, x: number, y: number, ease: string?, isPicked: boolean)
    if isPicked then
        paint:circle({ x = x, y = y, radius = RING, color = PICKED, outline = 2 })
    end
    if ease == "straight" then
        local points: { Point2 } = { { x = x, y = y - DOT - 1 }, { x = x + DOT + 1, y = y }, { x = x, y = y + DOT + 1 }, { x = x - DOT - 1, y = y } }
        paint:shape({ points = points, color = KEY })
    elseif ease == "hold" then
        paint:rect({ x = x - DOT, y = y - DOT, width = DOT * 2, height = DOT * 2, color = KEY })
    elseif ease and ease ~= "smooth" then
        local points: { Point2 } = { { x = x, y = y - DOT - 1 }, { x = x + DOT + 1, y = y + DOT }, { x = x - DOT - 1, y = y + DOT } }
        paint:shape({ points = points, color = KEY })
    else
        paint:circle({ x = x, y = y, radius = DOT, color = KEY })
    end
end

-- What the strip's help says about some keys, like "Up/Down next
-- key", or nil when the device in use has no key for one of them (a
-- controller has buttons for only some), so the help leaves it out.
local function said(names: { string }, words: string): string?
    local keys = {}
    for _, name in names do
        local action = Input.getAction(`timeline_{name}`)
        if not (action and action.keyText) then
            return nil
        end
        table.insert(keys, action.keyText)
    end
    return `{table.concat(keys, "/")} {words}`
end

local function helpLine(parts: { { any } }): string
    local shown = {}
    for _, part in parts do
        local text = said(part[1], part[2])
        if text then
            table.insert(shown, text)
        end
    end
    return table.concat(shown, " · ")
end

local function helpLines(): (string, string)
    local editing = helpLine({
        { { "drag" }, "drags keys" },
        { { "copy" }, "copies" },
        { { "remove" }, "removes" },
        { { "ease" }, "easing" },
        { { "handles" }, "curve handles" },
    })
    local moving = helpLine({
        { { "previous", "next" }, "next key" },
        { { "previous_shot", "next_shot" }, "shots" },
        { { "new_shot" }, "new shot" },
        { { "onion" }, "onion skin" },
        { { "constrain" }, "constraint" },
    })
    return editing, moving
end

local function draw(paint: Painter, width: number, height: number)
    local shown = shownNow()
    local playhead = playheadNow()
    local span = math.max(SHORTEST, shown.length + AFTER_LAST)
    local left, right = NAMES, width - PAD
    local ease, handles = keyAtPlayhead()
    local bottom = height - PAD - HELP - (if ease then CURVE else 0)
    local function xOf(seconds: number): number
        return left + (right - left) * math.clamp(seconds / span, 0, 1)
    end
    paint:rect({ width = width, height = height, color = BACKGROUND, corners = 6 })
    for second = 0, math.floor(span), labelEvery(span) do
        local x = xOf(second)
        paint:line({ from = { x = x, y = PAD + RULER - 4 }, to = { x = x, y = bottom }, color = RULE, width = 1 })
        -- The last label would hang off the right edge, so it's left out.
        if x + LABEL_ROOM <= right then
            paint:text({ text = `{second}`, x = x + 3, y = PAD, textSize = TEXT_SIZE, color = TEXT })
        end
    end
    local said = `Shot {shown.shot}/{shown.shots} · {string.format("%.2f", playhead)} s`
    paint:text({ text = said, x = PAD, y = PAD, width = NAMES - PAD, textSize = TEXT_SIZE, color = TEXT })
    if #shown.things == 0 then
        paint:text({ text = "Click a thing to put it on the timeline", x = left, y = PAD + RULER, textSize = TEXT_SIZE, color = TEXT })
    end
    for index = 1, math.min(#shown.things, MOST_ROWS) do
        local thing = shown.things[index]
        local y = PAD + RULER + (index - 1) * ROW
        paint:text({ text = thing.name, x = PAD, y = y, width = NAMES - PAD * 2, textSize = TEXT_SIZE, color = TEXT })
        for at, seconds in thing.keys do
            drawKey(paint, xOf(seconds), y + ROW / 2, thing.eases[at], math.abs(seconds - playhead) <= SAME_KEY)
        end
    end
    -- Each sound clip as a bar over the time it plays, after the things.
    local clipsFrom = PAD + RULER + math.min(#shown.things, MOST_ROWS) * ROW
    for index = 1, math.min(#shown.audio, MOST_CLIP_ROWS) do
        local clip = shown.audio[index]
        local y = clipsFrom + (index - 1) * ROW
        local label = if clip.speaks then `Voice: {clip.sound}` else `Sound: {clip.sound}`
        paint:text({ text = label, x = PAD, y = y, width = NAMES - PAD * 2, textSize = TEXT_SIZE - 2, color = DIM })
        local from, to = xOf(clip.start), xOf(clip.start + clip.length)
        paint:rect({ x = from, y = y + 6, width = math.max(to - from, 2), height = ROW - 12, color = CLIP, corners = 3 })
    end
    local x = xOf(playhead)
    paint:line({ from = { x = x, y = PAD }, to = { x = x, y = bottom }, color = PLAYHEAD, width = 2 })
    if ease then
        drawCurve(paint, PAD, bottom + (CURVE - CURVE_BOX) / 2, ease, handles)
        bottom += CURVE
    end
    local editing, moving = helpLines()
    paint:text({ text = editing, x = PAD, y = bottom + 4, textSize = TEXT_SIZE - 2, color = DIM })
    paint:text({ text = moving, x = PAD, y = bottom + 4 + HELP_LINE, textSize = TEXT_SIZE - 2, color = DIM })
end

-- ============================================================
-- 3. Keys
-- ============================================================

-- On a controller: the D-pad scrubs and jumps between keys, holding
-- LB drags the keys while you scrub, and the right stick's click
-- changes how they ease.
local function timelineAction(name: string, key: KeyName, label: string, button: ControllerButton?): InputAction
    local options: InputActionOptions = {
        keys = { key },
        buttons = if button then { button } else nil,
        title = `Timeline: {label}`,
        category = "Tool gun",
    }
    return Input.action(`timeline_{name}`, options)
end

local function ask(action: string, seconds: number?)
    Net.send(Shared.TimelineAct, { action = action, seconds = math.max(seconds or 0, 0) })
end

-- `isOut` and `card` come from client/tools.luau: true while the tool
-- gun is out with Timeline picked, and the tool's card the strip goes
-- in.
local function start(isOut: () -> boolean, card: UIPanel)
    local strip = UI.canvas({
        parent = card,
        width = WIDTH,
        height = PAD * 2 + RULER + ROW + HELP,
        visible = false,
        everyFrame = true,
        draw = draw,
    })
    local back = timelineAction("back", "Left", "scrub back", "DpadLeft")
    local forward = timelineAction("forward", "Right", "scrub forward", "DpadRight")
    local dragging = timelineAction("drag", "Shift", "hold to drag the keys at the playhead", "LeftShoulder")
    local copying = timelineAction("copy", "Alt", "hold to drag copies of the keys at the playhead")
    -- What a scrub step asks for, by what's held with it.
    local function scrubVerb(): string
        return if dragging:isDown() then "move" elseif copying:isDown() then "copy" else "seek"
    end
    local function whenOut(act: () -> ())
        return function()
            if isOut() then
                act()
            end
        end
    end
    timelineAction("handles", "B", "move a curve handle with the arrows: the first, the second, or none").pressed:connect(whenOut(function()
        editingHandle = (editingHandle + 1) % 3
    end))
    -- While a handle is being edited, the arrows move it.
    local function moveHandle(dx: number, dy: number): boolean
        if editingHandle == 0 then
            return false
        end
        Net.send(Shared.TimelineHandle, { handle = editingHandle, dx = dx, dy = dy })
        return true
    end
    timelineAction("start", "Home", "back to the start").pressed:connect(whenOut(function()
        ask("seek", 0)
    end))
    timelineAction("remove", "Delete", "remove the keys at the playhead").pressed:connect(whenOut(function()
        ask("remove")
    end))
    timelineAction("ease", "End", "change how the keys at the playhead ease", "RightStick").pressed:connect(whenOut(function()
        ask("ease")
    end))
    timelineAction("previous_shot", "PageUp", "the shot before").pressed:connect(whenOut(function()
        ask("previousShot")
    end))
    timelineAction("next_shot", "PageDown", "the shot after").pressed:connect(whenOut(function()
        ask("nextShot")
    end))
    timelineAction("new_shot", "Insert", "a new shot").pressed:connect(whenOut(function()
        ask("newShot")
    end))
    timelineAction("constrain", "J", "hold the last keyed thing to what you aim at: follow, aim, or stay").pressed:connect(whenOut(function()
        ask("constrain")
    end))
    local JUMPS: { [string]: number } = { previous = -1, next = 1 }
    for name, direction in JUMPS do
        local label = if direction < 0 then "jump to the key before" else "jump to the key after"
        timelineAction(name, if direction < 0 then "Up" else "Down", label, if direction < 0 then "DpadUp" else "DpadDown").pressed:connect(whenOut(function()
            if moveHandle(0, -direction) then
                return
            end
            local seconds = keyBeside(direction)
            if seconds then
                ask("seek", seconds)
            end
        end))
    end
    -- Where we've asked the playhead to go while a key is held, so a
    -- sweep runs on from our own ask, not from the server's last
    -- answer, which is a moment behind.
    local asked = 0
    local held = 0
    local sinceSent = 0
    local function tap(direction: number)
        asked = math.max(playheadNow() + direction * STEP, 0)
        held = 0
        ask(scrubVerb(), asked)
    end
    back.pressed:connect(whenOut(function()
        if not moveHandle(-1, 0) then
            tap(-1)
        end
    end))
    forward.pressed:connect(whenOut(function()
        if not moveHandle(1, 0) then
            tap(1)
        end
    end))
    Events.Update:connect(function(seconds)
        local out = isOut()
        strip.visible = out
        if not out then
            return
        end
        strip.height = heightFor(shownNow())
        local direction = (if forward:isDown() then 1 else 0) - (if back:isDown() then 1 else 0)
        if direction == 0 or editingHandle > 0 then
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
            ask(scrubVerb(), asked)
        end
    end)
end

return table.freeze({ start = start })
