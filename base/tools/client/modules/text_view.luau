--!strict

-- ============================================================
-- The tool gun: words on things, on every player's game
-- ============================================================
-- The Text tool (server/modules/text_signs.luau) writes words on a
-- side of a thing: a sign board it placed, or any prop. The server
-- keeps them in the thing's "tools_text" value, which every player's
-- game sees, and tags the thing "tools_text". Here we draw them with a
-- UI.worldLabel that follows the thing, flat on that side, in the
-- world's own size (1 pixel a centimetre), so they read like paint.
--
-- With streamer mode on in the game's settings, any player's name in
-- the words shows the way the settings say (Players.shownText).
--
-- Nothing is looked at on a timer: a label is drawn when a thing with
-- words reaches this game (Events.EntityStreamedIn) or its words
-- change (entity.valueChanged), and goes when the thing leaves or its
-- words are taken off. So a world with 500 signs costs nothing a frame.
-- ============================================================

local PaintColors = require("../../shared/modules/paint_colors")

local VALUE = "tools_text"
-- How far off the side the words float, so they never flicker into it.
local OFF_THE_SIDE = 0.003

type Shown = { label: UIWorldLabel, said: string }

local shown: { [number]: Shown } = {}

local function asVector(value: any, otherwise: vector): vector
    if type(value) ~= "table" then
        return otherwise
    end
    return vector.create(tonumber(value.x) or 0, tonumber(value.y) or 0, tonumber(value.z) or 0)
end

-- The turn, in degrees, that faces the label's front (+Z) out of a
-- side of the thing, with its up as near the thing's up as it can be.
local function facing(side: vector): vector
    local yaw = math.deg(math.atan2(side.x, side.z))
    local level = math.sqrt(side.x * side.x + side.z * side.z)
    local pitch = -math.deg(math.atan2(side.y, level))
    return vector.create(pitch, yaw, 0)
end

local function colorOf(index: any): Color
    local picked = PaintColors[tonumber(index) or 0] or PaintColors[7]
    return Color.new(picked.color.x, picked.color.y, picked.color.z)
end

-- The value as one string, to tell when it changed.
local function said(words: any): string
    return `{words.text}|{words.size}|{words.color}|{Players.shownText(tostring(words.text))}`
end

local function draw(thing: Entity, words: any)
    local side = vector.normalize(asVector(words.side, vector.create(0, 0, 1)))
    local spot = asVector(words.spot, vector.zero) + side * OFF_THE_SIDE
    local label = UI.worldLabel({
        entity = thing,
        position = spot,
        rotation = facing(side),
        billboard = false,
        constantSize = false,
        text = Players.shownText(tostring(words.text or "")),
        textSize = math.clamp(tonumber(words.size) or 10, 4, 512),
        color = colorOf(words.color),
        outline = 0,
    })
    shown[thing.id] = { label = label, said = said(words) }
end

local function forget(id: number)
    local each = shown[id]
    if each then
        if each.label:isValid() then
            each.label:destroy()
        end
        shown[id] = nil
    end
end

-- Draws the thing's words as they are now, or takes them away.
local function refresh(thing: Entity)
    local words = thing:getValue(VALUE)
    if type(words) ~= "table" then
        forget(thing.id)
        return
    end
    local each = shown[thing.id]
    if not each or each.said ~= said(words) or not each.label:isValid() then
        forget(thing.id)
        draw(thing, words)
    end
end

-- Any thing can be written on later, so each one that reaches this
-- game is listened to for its words.
local function watch(thing: Entity)
    thing.valueChanged:connect(function(key)
        if key == VALUE then
            refresh(thing)
        end
    end)
    refresh(thing)
end

local function start()
    for _, thing in Entities.all() do
        watch(thing)
    end
    Events.EntityStreamedIn:connect(watch)
    Events.EntityStreamedOut:connect(forget)
    -- Streamer mode may have changed: draw every name the way it says now.
    Events.SettingsClosed:connect(function()
        for id in shown do
            forget(id)
        end
        for _, thing in Entities.all() do
            refresh(thing)
        end
    end)
end

return table.freeze({ start = start })
