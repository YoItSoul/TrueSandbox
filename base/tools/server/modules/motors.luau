--!strict

-- ============================================================
-- The tool gun: motors
-- ============================================================
-- A motor is a hinge that turns by itself. Lasso two objects with the
-- Motor tool and the second turns about the way the second surface
-- faces, at the speed you picked, pushing with up to its torque.
-- Hold Forward or Back (or press it, if the keys toggle) and it turns
-- that way; let go and it swings free like a plain hinge. With neither
-- key it always turns. Windmills, turntables, a cart driven at its
-- axle.
--
-- Back and forth makes it a muscle: while it runs, it swings out by
-- Swing and back to where it was made, over and over. Forward swings
-- it out one way and Back the other.
--
-- It's built on Physics.hinge's motor: the hinge's `motor` changes
-- while it lives ({ speed, torque } spins it, { speed, torque, angle }
-- turns it to that angle and holds it there, nil lets it swing free).
-- The keys come from the tool menu and are bound with key_binds.luau,
-- like thrusters and hydraulics. A save or a paste keeps the motor as
-- it is at that moment, but not its keys, like a hydraulic's.
-- ============================================================

local KeyBinds = require("./key_binds")

-- How long a muscle holds at each end before it swings back, in
-- seconds, so the swing reads as a push and not a wobble.
local MUSCLE_HOLD = 0.2

export type MotorSettings = {
    speed: number,
    torque: number,
    forward: string,
    back: string,
    toggles: boolean,
    backAndForth: boolean,
    swing: number,
}

-- Each motor remembers its hinge, its settings, which keys are on,
-- and, as a muscle, whether it's swinging out and since when.
type Motor = {
    hinge: ServerJoint,
    settings: MotorSettings,
    forwardOn: boolean,
    backOn: boolean,
    isOut: boolean,
    since: number,
}

local motors: { Motor } = {}
-- Only while there's a motor does it run each tick (Muscles, below).
local followMotors: () -> ()

local function hasKeys(motor: Motor): boolean
    return motor.settings.forward ~= "" or motor.settings.back ~= ""
end

-- Which way it turns now: 1 forward, -1 back, 0 not at all.
local function direction(motor: Motor): number
    if not hasKeys(motor) then
        return 1
    end
    local way = (if motor.forwardOn then 1 else 0) - (if motor.backOn then 1 else 0)
    return way
end

local function wanted(motor: Motor): HingeMotor?
    local way = direction(motor)
    local settings = motor.settings
    if way == 0 then
        return nil
    end
    if not settings.backAndForth then
        return { speed = settings.speed * way, torque = settings.torque }
    end
    local angle = if motor.isOut then settings.swing * way else 0
    return { speed = settings.speed, torque = settings.torque, angle = angle }
end

local function drive(motor: Motor)
    if motor.hinge:isValid() then
        motor.hinge.motor = wanted(motor)
    end
end

local function bindKey(owner: ServerPlayer, motor: Motor, key: string, onChange: (on: boolean) -> ())
    if key == "" then
        return
    end
    KeyBinds.bind(owner, key, motor.settings.toggles, function()
        return motor.hinge:isValid()
    end, function(on)
        onChange(on)
        motor.isOut = on
        motor.since = Timers.now()
        drive(motor)
    end)
end

-- `strength` is the Motor tool's Strength, in kilograms (false: it
-- never snaps), from server/modules/strengths.luau.
local function fitMotor(
    owner: ServerPlayer,
    first: Entity | EntityBone,
    second: Entity | EntityBone,
    axis: vector,
    strength: number | false,
    settings: MotorSettings
): ServerJoint
    local hinge = Physics.hinge(first, second, { axis = axis, strength = strength })
    local motor: Motor = {
        hinge = hinge,
        settings = settings,
        forwardOn = false,
        backOn = false,
        isOut = true,
        since = Timers.now(),
    }
    table.insert(motors, motor)
    followMotors()
    bindKey(owner, motor, settings.forward, function(on)
        motor.forwardOn = on
    end)
    bindKey(owner, motor, settings.back, function(on)
        motor.backOn = on
    end)
    drive(motor)
    return hinge
end

-- ============================================================
-- Muscles, every physics step
-- ============================================================
-- A muscle that's running turns out or back at its speed, so it's
-- there after Swing / Speed seconds; it holds a moment, then turns
-- the other way.

local function swingTime(settings: MotorSettings): number
    return settings.swing / settings.speed + MUSCLE_HOLD
end

local tickListener: Connection? = nil

local function everyTick()
    local now = Timers.now()
    for index = #motors, 1, -1 do
        local motor = motors[index]
        if not motor.hinge:isValid() then
            table.remove(motors, index)
        elseif motor.settings.backAndForth and direction(motor) ~= 0 and now - motor.since >= swingTime(motor.settings) then
            motor.isOut = not motor.isOut
            motor.since = now
            drive(motor)
        end
    end
    if #motors == 0 and tickListener then
        tickListener:disconnect()
        tickListener = nil
    end
end

function followMotors()
    if not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

return table.freeze({ fitMotor = fitMotor })
