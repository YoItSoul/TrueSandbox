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
-- keys it was made with, even after a save.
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
-- 3. A hoverball is a kind of entity
-- ============================================================
-- Its settings, its height, and whether it's on are values, so a
-- hoverball that comes back from a save holds its height again. The
-- game hands us each hoverball (onSpawned): a new one, one back from
-- a save, or every one in the world when this mod reloads. We keep a
-- working copy of it here, find the object it's welded to, and bind
-- its keys for its owner.

type Hoverball = {
    ball: ServerEntity,
    object: Entity?,
    height: number,
    settings: HoverballSettings,
    goingUp: boolean,
    goingDown: boolean,
    isOn: boolean,
}

local hoverballs: { [number]: Hoverball } = {}

local function weldedTo(ball: ServerEntity): Entity?
    for _, joint in Physics.jointsOf(ball) do
        local other = if joint.first.id == ball.id then joint.second else joint.first
        if other.id ~= ball.id then
            return other
        end
    end
    return nil
end

local function settingsOf(ball: ServerEntity): HoverballSettings
    return {
        up = ball:getValue("up", DEFAULTS.up),
        down = ball:getValue("down", DEFAULTS.down),
        toggle = ball:getValue("toggle", DEFAULTS.toggle),
        speed = ball:getValue("speed", DEFAULTS.speed),
        resistance = ball:getValue("resistance", DEFAULTS.resistance),
        strength = ball:getValue("strength", DEFAULTS.strength),
    }
end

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
                hover.ball:setValue("isOn", hover.isOn)
                hover.ball:setValue("height", hover.height)
            end
        end)
    end
end

local function takeOver(ball: ServerEntity)
    local hover: Hoverball = {
        ball = ball,
        object = weldedTo(ball),
        height = ball:getValue("height", ball.position.y),
        settings = settingsOf(ball),
        goingUp = false,
        goingDown = false,
        isOn = ball:getValue("isOn", true),
    }
    hoverballs[ball.id] = hover
    if ball.owner then
        bindKeys(ball.owner, hover)
    end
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
    if climb ~= 0 then
        hover.height += climb * settings.speed * deltaSeconds
        hover.ball:setValue("height", hover.height)
    end
    local object = hover.object
    local carried = hover.ball.mass + (if object and object:isValid() then object.mass else 0)
    local mass = math.min(carried, HOLDS_KG * settings.strength)
    local velocity = hover.ball.velocity
    local miss = hover.height - hover.ball.position.y
    local pull = math.clamp(miss * SPRING - velocity.y * DAMPING, -MOST_PULL, MOST_PULL)
    local slowing = -velocity * settings.resistance
    local push = vector.create(slowing.x, GRAVITY + pull + slowing.y, slowing.z) * mass
    hover.ball:push(push * deltaSeconds)
end

local Hoverball = Entities.define("hoverball", {
    model = "tool_hoverball",
    onSpawned = takeOver,
    onStep = function(ball, deltaSeconds)
        local hover = hoverballs[ball.id]
        if hover and hover.isOn then
            hold(hover, deltaSeconds)
        end
    end,
    onRemoved = function(ball)
        hoverballs[ball.id] = nil
    end,
})

-- ============================================================
-- 5. Fitting a hoverball
-- ============================================================
-- It takes your settings from the tool menu as values, and starts
-- at the height it's fitted at.

local function fitHoverball(owner: ServerPlayer, object: ServerEntity, spot: vector, facing: vector): ServerEntity
    local settings = hoverballSettings.of(owner)
    local at = spot + facing * SURFACE_GAP
    local ball = Hoverball:spawn(at, {
        owner = owner,
        values = {
            up = settings.up,
            down = settings.down,
            toggle = settings.toggle,
            speed = settings.speed,
            resistance = settings.resistance,
            strength = settings.strength,
            height = at.y,
        },
    })
    Physics.weld(object, ball)
    return ball
end

return table.freeze({ fitHoverball = fitHoverball })
