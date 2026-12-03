--!strict

-- ============================================================
-- The tool gun: the effects Trails and Emitter play
-- ============================================================
-- Effects made from numbers (Effects.define), so they need no
-- pictures. shared/tools.luau requires this module, so it runs on the
-- server and on every player's game, and an effect the server plays
-- shows for everyone near enough.
-- ============================================================

local PAINT_COLORS = require("./paint_colors")

-- ============================================================
-- 1. Trails
-- ============================================================
-- A trail is glowing dots left behind a moving object. There's one
-- effect for each paint color and length. The server plays it on
-- the object every REPLAY_SECONDS, a little longer each time so they
-- overlap, so a player who comes near later sees it soon.

local REPLAY_SECONDS = 10
local DOTS_A_SECOND = 60
local TRAIL_WIDTH = 0.15 -- The width a scale of 1 draws, in meters.

type Length = { title: string, seconds: number }

local LENGTHS: { Length } = {
    { title = "Short", seconds = 1 },
    { title = "Medium", seconds = 3 },
    { title = "Long", seconds = 6 },
}

local function trailName(color: number, length: number): string
    return `trail_{color}_{length}`
end

local function defineTrail(color: number, length: number)
    local paint = PAINT_COLORS[color].color
    local lasts = REPLAY_SECONDS + 0.5
    Effects.define(trailName(color, length), {
        duration = lasts,
        layers = {
            {
                kind = "trail",
                count = math.floor(DOTS_A_SECOND * lasts),
                lifetime = LENGTHS[length].seconds,
                particleSize = TRAIL_WIDTH,
                speed = 0,
                blend = "add",
                brightness = 2,
                color = Color.new(paint.x, paint.y, paint.z),
            },
        },
    })
end

for color in PAINT_COLORS do
    for length in LENGTHS do
        defineTrail(color, length)
    end
end

-- ============================================================
-- 2. Emitters
-- ============================================================
-- What Emitter can give off, each a short burst out of the side you
-- whipped (along the normal it's played with).

local OUT = vector.create(0, 0, 1)

type Burst = { title: string, layers: { EffectLayerDefinition } }

local BURSTS: { Burst } = {
    {
        title = "Sparks",
        layers = {
            { kind = "sparks", count = { 8, 14 }, speed = { 2, 5 }, lifetime = { 0.2, 0.5 }, particleSize = { 0.01, 0.025 }, gravity = 1, direction = OUT, spread = 40, color = Color.new(1, 0.75, 0.4), brightness = 4 },
        },
    },
    {
        title = "Debris",
        layers = {
            { kind = "debris", count = { 4, 8 }, speed = { 1, 3 }, lifetime = { 0.6, 1.2 }, particleSize = { 0.02, 0.05 }, gravity = 1, direction = OUT, spread = 50, color = Color.new(0.55, 0.5, 0.42) },
        },
    },
    {
        title = "Water",
        layers = {
            { kind = "debris", count = { 15, 25 }, speed = { 1.5, 3.5 }, lifetime = { 0.4, 0.9 }, particleSize = { 0.02, 0.05 }, gravity = 1, direction = OUT, spread = 20, spreadRadius = 0.05, color = Color.new(0.85, 0.92, 1) },
        },
    },
    {
        title = "Bubbles",
        layers = {
            { kind = "debris", count = { 3, 6 }, speed = { 0.2, 0.6 }, lifetime = { 1.5, 3 }, particleSize = { 0.03, 0.07 }, gravity = -0.15, direction = OUT, spread = 60, color = Color.new(0.9, 0.95, 1) },
        },
    },
    {
        title = "Flash",
        layers = {
            { kind = "flash", size = 0.4, fadeSeconds = 0.08, brightness = 8, color = Color.new(1, 0.85, 0.6) },
            { kind = "light", color = Color.new(1, 0.8, 0.5), energy = 4, range = 6, size = 0, fadeSeconds = 0.1 },
        },
    },
}

local burstNames: { string } = {}
for index, burst in BURSTS do
    burstNames[index] = Effects.define(`burst_{index}`, { duration = 1, layers = burst.layers })
end

local lengthTitles: { string } = {}
for _, length in LENGTHS do
    table.insert(lengthTitles, length.title)
end

local burstTitles: { string } = {}
for _, each in BURSTS do
    table.insert(burstTitles, each.title)
end

return table.freeze({
    REPLAY_SECONDS = REPLAY_SECONDS,
    TRAIL_WIDTH = TRAIL_WIDTH,
    lengthTitles = lengthTitles,
    burstTitles = burstTitles,
    trailName = function(color: number, length: number): string
        return `tools:{trailName(color, length)}`
    end,
    burstName = function(index: number): string?
        return burstNames[index]
    end,
})
