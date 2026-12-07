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
-- ============================================================

local PaintColors = require("../../shared/modules/paint_colors")

local TAG = "tools_text"
local VALUE = "tools_text"
local LOOK_EVERY = 0.2 -- seconds between looks for words that came, changed, or went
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

local function look()
    local seen: { [number]: boolean } = {}
    for _, thing in Entities.withTag(TAG) do
        local words = thing:getValue(VALUE)
        if type(words) == "table" then
            seen[thing.id] = true
            local each = shown[thing.id]
            if not each or each.said ~= said(words) or not each.label:isValid() then
                forget(thing.id)
                draw(thing, words)
            end
        end
    end
    for id in shown do
        if not seen[id] then
            forget(id)
        end
    end
end

-- Each look also notices streamer mode going on or off: the words as
-- they'd show now are part of what's compared (said).
local function start()
    Timers.every(LOOK_EVERY, look)
end

return table.freeze({ start = start })
