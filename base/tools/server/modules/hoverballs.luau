--!strict

-- ============================================================
-- The tool gun: hoverballs
-- ============================================================
-- Whip an object and a hoverball welds on where you hit. It holds
-- the object at the height it was at, like it's sitting on an
-- invisible shelf. Hold your "up" or "down" key to move that shelf,
-- and press the toggle key to switch the hoverball off and on.
--
-- Three settings come from the tool menu, like Garry's Mod:
--   speed       how fast up and down move the target height
--   resistance  how much it slows the object, so it doesn't drift
--   strength    how much weight it can hold (1 is about 100 kg)
--
-- Keys are bound with key_binds.luau, so each hoverball keeps the
-- keys it was made with.
-- ============================================================

local Shared = require("../../shared/tools")
local KeyBinds = require("./key_binds")
local PlayerSettings = require("./player_settings")

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================

local GRAVITY = 9.8
local HOLDS_KG = 100 -- Weight one strength holds.
local SPRING = 18 -- How hard it pulls back toward its height.
local DAMPING = 6 -- How quickly it stops bobbing.
local MOST_PULL = 25 -- The most it speeds up or down, in m/s^2, on top of gravity.
local SURFACE_GAP = 0.16 -- How far off the surface the ball sits.

-- ============================================================
-- 2. Each player's settings
-- ============================================================

export type HoverballSettings = {
    up: string,
    down: string,
    toggle: string,
    speed: number,
    resistance: number,
    strength: number,
}

local DEFAULTS: HoverballSettings = { up = "", down = "", toggle = "", speed = 1, resistance = 1, strength = 1 }

local hoverballSettings = PlayerSettings.new(function(): HoverballSettings
    return table.clone(DEFAULTS)
end)

Net.listen(Shared.HoverballSettings, function(player, wanted)
    hoverballSettings.set(player, {
        up = string.sub(wanted.up, 1, 24),
        down = string.sub(wanted.down, 1, 24),
        toggle = string.sub(wanted.toggle, 1, 24),
        speed = math.clamp(wanted.speed, 0, 20),
        resistance = math.clamp(wanted.resistance, 0, 10),
        strength = math.clamp(wanted.strength, 0.1, 10),
    })
end)

-- ============================================================
-- 3. Fitting a hoverball
-- ============================================================

type Hoverball = {
    ball: ServerEntity,
    object: ServerEntity,
    height: number,
    settings: HoverballSettings,
    goingUp: boolean,
    goingDown: boolean,
    isOn: boolean,
}

local hoverballs: { Hoverball } = {}

local function bindKeys(owner: ServerPlayer, hover: Hoverball)
    local function isAlive(): boolean
        return hover.ball:isValid()
    end
    local settings = hover.settings
    if settings.up ~= "" then
        KeyBinds.bind(owner, settings.up, false, isAlive, function(active)
            hover.goingUp = active
        end)
    end
    if settings.down ~= "" then
        KeyBinds.bind(owner, settings.down, false, isAlive, function(active)
            hover.goingDown = active
        end)
    end
    if settings.toggle ~= "" then
        KeyBinds.bind(owner, settings.toggle, false, isAlive, function(active)
            if active then
                hover.isOn = not hover.isOn
                hover.height = hover.ball.position.y
            end
        end)
    end
end

local function fitHoverball(owner: ServerPlayer, object: ServerEntity, spot: vector, facing: vector): ServerEntity
    local ball = Entities.spawn("tool_hoverball", spot + facing * SURFACE_GAP, { owner = owner })
    Physics.weld(object, ball)
    local hover: Hoverball = {
        ball = ball,
        object = object,
        height = ball.position.y,
        settings = hoverballSettings.of(owner),
        goingUp = false,
        goingDown = false,
        isOn = true,
    }
    table.insert(hoverballs, hover)
    bindKeys(owner, hover)
    return ball
end

-- ============================================================
-- 4. Holding things up, every physics step
-- ============================================================
-- A spring pulls the ball toward its height and damping stops it
-- bobbing. On top of that it cancels gravity for the weight it
-- carries, up to what its strength allows.

local function hold(hover: Hoverball, deltaSeconds: number)
    local settings = hover.settings
    local climb = (if hover.goingUp then 1 else 0) - (if hover.goingDown then 1 else 0)
    hover.height += climb * settings.speed * deltaSeconds
    local carried = hover.ball.mass + (if hover.object:isValid() then hover.object.mass else 0)
    local mass = math.min(carried, HOLDS_KG * settings.strength)
    local velocity = hover.ball.velocity
    local miss = hover.height - hover.ball.position.y
    local pull = math.clamp(miss * SPRING - velocity.y * DAMPING, -MOST_PULL, MOST_PULL)
    local slowing = -velocity * settings.resistance
    local push = vector.create(slowing.x, GRAVITY + pull + slowing.y, slowing.z) * mass
    hover.ball:applyImpulse(push * deltaSeconds)
end

Events.FixedUpdate:connect(function(deltaSeconds)
    for index = #hoverballs, 1, -1 do
        local hover = hoverballs[index]
        if not hover.ball:isValid() then
            table.remove(hoverballs, index)
        elseif hover.isOn then
            hold(hover, deltaSeconds)
        end
    end
end)

return table.freeze({ fitHoverball = fitHoverball })
