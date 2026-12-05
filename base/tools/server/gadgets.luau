--!strict

-- ============================================================
-- The tool gun: wheels, buttons, trails, and emitters
-- ============================================================
-- Four tools that add something that keeps working (each defined in
-- shared/tools.luau):
--
--   Wheel    a tyre on a hinge, which your keys drive
--   Button   any object becomes a button that works your keys
--   Trails   a glowing line follows the object
--   Emitter  the object gives off sparks, water, and so on
--
-- A wheel is a kind of entity (Entities.define), so it comes back
-- from a save. The other three change an object of any kind, so
-- they mark it with a tag and keep their settings in a value. Tags
-- and values come back from a save with the object, and every
-- second we look at what's tagged, so buttons, trails, and emitters
-- work again after a save or when this mod reloads.
-- ============================================================

local Shared = require("../shared/tools")
local PutBack = require("./modules/put_back")
local KeyBinds = require("./modules/key_binds")
local Strengths = require("./modules/strengths")

type Chosen = { read [string]: number | boolean | string }

local FRONT = vector.create(0, 0, 1)
local LOOK_EVERY_SECONDS = 1

-- Everything here goes on the player's undo list like the tool gun's
-- other things (server/tools.luau).
local function undoableThing(player: ServerPlayer, text: string, thing: ServerEntity)
    Undo.add(player, {
        text = text,
        entities = { thing },
        undo = function()
            if thing:isValid() then
                thing:destroy()
            end
        end,
    })
end

-- ============================================================
-- 1. Wheels
-- ============================================================
-- A wheel stands out from the side you whipped, its axle (the
-- tyre's front, +Z) along that side's normal, on a hinge about the
-- same line. It doesn't bump into the object it's on. Each step a
-- wheel whose key is held turns itself about its axle, and the hinge
-- passes that on, so the object rolls along.
--
-- "Forward" rolls the way you faced when you put the wheel on. The
-- wheels on a car's left and right sides have axles pointing
-- opposite ways, so turning each the same way about its own axle
-- would roll them in opposite directions, and the car would spin on
-- the spot. Each wheel keeps a `direction`, 1 or -1, chosen so its
-- forward key rolls it toward where you looked.
--
-- The tyre is True Content's. When that mod isn't loaded, defining
-- the wheel fails; we try again at each use, and the Wheel tool says
-- in the chat what it needs. Every other tool works without it.

local WHEEL_MODEL = "true:old_tyre"
local NEEDS_TYRE = "Wheel needs the True Content mod, for its tyre."

local WHEEL: EntityDefinition = {
    model = WHEEL_MODEL,
    values = { forward = "", back = "", torque = 150 },
    onSpawned = function(wheel)
        local owner = wheel.owner
        if not owner then
            return
        end
        local function isAlive(): boolean
            return wheel:isValid()
        end
        for _, way in { "forward", "back" } do
            local key = wheel:getValue(way, "")
            if key ~= "" then
                KeyBinds.bind(owner, key, false, isAlive, function(active)
                    wheel:setValue(`{way}Held`, active)
                end)
            end
        end
    end,
    onStep = function(wheel, _deltaSeconds)
        local forward = if wheel:getValue("forwardHeld", false) then 1 else 0
        local back = if wheel:getValue("backHeld", false) then 1 else 0
        if forward ~= back then
            local torque = wheel:getValue("torque", 150) :: number
            local direction = wheel:getValue("direction", 1) :: number
            wheel:applyTorque(wheel:toWorldDirection(FRONT) * torque * direction * (forward - back))
        end
    end,
}

local wheelKind: EntityKind? = nil

local function defineWheel(): EntityKind?
    if not wheelKind then
        local isDefined, kind = pcall(Entities.define, "wheel", WHEEL)
        wheelKind = if isDefined then kind else nil
    end
    return wheelKind
end

defineWheel()

-- Turning about `axle` one way rolls a wheel on the ground toward
-- axle x up. If that's away from where the player looks, forward
-- turns it the other way. A wheel lying flat rolls nowhere, so it
-- keeps 1.
local function rollingDirection(axle: vector, looking: vector): number
    local rolls = vector.cross(axle, vector.create(0, 1, 0))
    return if vector.dot(rolls, looking) < 0 then -1 else 1
end

local function fitWheel(player: ServerPlayer, catch: ToolCatch, chosen: Chosen)
    local kind = defineWheel()
    if not kind then
        Messages.post("chat:tell", { matchId = player.matchId, text = NEEDS_TYRE })
        return
    end
    local object = catch.entity :: ServerEntity
    local wheel = kind:spawn(catch.point + catch.normal * Shared.WHEEL_GAP, {
        owner = player,
        rotation = Shared.facingFront(catch.normal),
        values = {
            forward = chosen.forward :: string,
            back = chosen.back :: string,
            torque = chosen.torque :: number,
            direction = rollingDirection(catch.normal, player.lookDirection),
        },
    })
    Physics.hinge(object, wheel, {
        axis = catch.normal,
        pivot = wheel.position,
        strength = Strengths.strengthFor(Shared.STRENGTH.unbreakable, object, wheel),
    })
    Physics.noCollide(object, wheel)
    undoableThing(player, "Wheel", wheel)
end

Tools.onUse("wheel", function(player, catches, chosen)
    if catches[1].entity then
        fitWheel(player, catches[1], chosen)
    end
end)

-- ============================================================
-- 2. Buttons
-- ============================================================
-- A button keeps its key, whether it toggles, how long a press holds
-- the key, and who made it, in the value "tools_button". Pressing it
-- works its maker's key (server/modules/key_binds.luau), whoever
-- presses it, so a friend can press the button on your door.

local BUTTON = "tools_button"
local BUTTON_TEXT = "Press"

local function makeButton(player: ServerPlayer, object: ServerEntity, chosen: Chosen)
    object:setValue(BUTTON, {
        key = chosen.key :: string,
        toggles = chosen.toggles :: boolean,
        seconds = chosen.seconds :: number,
        maker = player.matchId,
    })
    object:addTag(BUTTON)
    object.usable = true
    object.useText = BUTTON_TEXT
end

local function unmakeButton(object: ServerEntity)
    object:removeValue(BUTTON)
    object:removeTag(BUTTON)
    object.usable = false
    object.useText = nil
end

-- A toggling button presses and lets go at once, which flips what
-- it works. Otherwise it holds the key down for its seconds.
local function press(object: ServerEntity)
    local button = object:getValue(BUTTON, {} :: any)
    if type(button.key) ~= "string" or button.key == "" or type(button.maker) ~= "string" then
        return
    end
    KeyBinds.press(button.maker, button.key, true)
    if button.toggles then
        KeyBinds.press(button.maker, button.key, false)
        return
    end
    Timers.after(tonumber(button.seconds) or 0.5, function()
        KeyBinds.press(button.maker, button.key, false)
    end)
end

Events.PlayerUsed:connect(function(_player, object)
    if object and object:hasTag(BUTTON) then
        press(object)
    end
end)

-- What a button changes, so undo puts exactly that back.
local BUTTON_TOUCHES: PutBack.Touches = { fields = { "usable", "useText" }, values = { BUTTON }, tags = { BUTTON } }

Tools.onUse("button", function(player, catches, chosen)
    local object = catches[1].entity
    if object then
        PutBack.change(player, "Button", object, BUTTON_TOUCHES, function()
            makeButton(player, object, chosen)
        end)
    end
end)

Tools.onRightUse("button", function(player, catch)
    local object = catch.entity
    if object and object:hasTag(BUTTON) then
        PutBack.change(player, "Button: put back", object, BUTTON_TOUCHES, function()
            unmakeButton(object)
        end)
    end
end)

-- ============================================================
-- 3. Trails
-- ============================================================
-- The trail's color, length, and width are in the value
-- "tools_trail". Each trail effect lasts a little longer than
-- REPLAY_SECONDS, and we play the next one when that's up, so the
-- line never breaks.

local TRAIL = "tools_trail"
local TRAIL_REACH = 300

type Playing = { handle: EffectHandle, startedAt: number }
local trails: { [number]: Playing } = {}

local function playTrail(object: ServerEntity)
    local trail = object:getValue(TRAIL, {} :: any)
    local name = Shared.ToolEffects.trailName(tonumber(trail.color) or 1, tonumber(trail.length) or 1)
    local handle = Effects.play(name, object.position, {
        attachTo = object,
        scale = (tonumber(trail.width) or Shared.ToolEffects.TRAIL_WIDTH) / Shared.ToolEffects.TRAIL_WIDTH,
        reach = TRAIL_REACH,
    })
    trails[object.id] = { handle = handle, startedAt = Timers.now() }
end

local function stopTrail(object: Entity)
    local playing = trails[object.id]
    if playing then
        playing.handle:stop()
        trails[object.id] = nil
    end
end

local function keepTrailsGoing()
    local now = Timers.now()
    for _, object in Entities.withTag(TRAIL) do
        local playing = trails[object.id]
        if not playing or now - playing.startedAt >= Shared.ToolEffects.REPLAY_SECONDS then
            playTrail(object)
        end
    end
end

-- What a trail changes. Once undo has put the value and tag back,
-- the trail that's playing stops, and the one from before plays again.
local TRAIL_TOUCHES: PutBack.Touches = {
    values = { TRAIL },
    tags = { TRAIL },
    after = function(object)
        stopTrail(object)
        if object:hasTag(TRAIL) then
            playTrail(object)
        end
    end,
}

Tools.onUse("trail", function(player, catches, chosen)
    local object = catches[1].entity
    if object then
        PutBack.change(player, "Trail", object, TRAIL_TOUCHES, function()
            object:setValue(TRAIL, { color = chosen.color :: number, length = chosen.length :: number, width = chosen.width :: number })
            object:addTag(TRAIL)
            stopTrail(object)
            playTrail(object)
        end)
    end
end)

Tools.onRightUse("trail", function(player, catch)
    local object = catch.entity
    if object then
        PutBack.change(player, "Trail: put back", object, TRAIL_TOUCHES, function()
            object:removeValue(TRAIL)
            object:removeTag(TRAIL)
            stopTrail(object)
        end)
    end
end)

Events.EntityRemoved:connect(function(object)
    trails[object.id] = nil
end)

-- ============================================================
-- 4. Emitters
-- ============================================================
-- An emitter keeps what it gives off, how often, and the spot and
-- side it comes out of, in the object's own space, in the value
-- "tools_emitter". Every tenth of a second we play the bursts that
-- are due.

local EMITTER = "tools_emitter"
local EMIT_STEP_SECONDS = 0.1

local nextBurstAt: { [number]: number } = {}

local function asVector(list: any): vector
    if type(list) ~= "table" then
        return vector.zero
    end
    return vector.create(tonumber(list[1]) or 0, tonumber(list[2]) or 0, tonumber(list[3]) or 0)
end

local function asList(direction: vector): { number }
    return { direction.x, direction.y, direction.z }
end

local function burst(object: ServerEntity, now: number)
    local emitter = object:getValue(EMITTER, {} :: any)
    local name = Shared.ToolEffects.burstName(tonumber(emitter.burst) or 1)
    nextBurstAt[object.id] = now + math.max(tonumber(emitter.every) or 1, EMIT_STEP_SECONDS)
    if name then
        Effects.play(name, object:toWorld(asVector(emitter.spot)), { normal = object:toWorldDirection(asVector(emitter.side)) })
    end
end

Timers.every(EMIT_STEP_SECONDS, function()
    local now = Timers.now()
    for _, object in Entities.withTag(EMITTER) do
        if now >= (nextBurstAt[object.id] or 0) then
            burst(object, now)
        end
    end
end)

local EMITTER_TOUCHES: PutBack.Touches = {
    values = { EMITTER },
    tags = { EMITTER },
    after = function(object)
        nextBurstAt[object.id] = nil
    end,
}

Tools.onUse("emitter", function(player, catches, chosen)
    local catch = catches[1]
    local object = catch.entity
    if object then
        PutBack.change(player, "Emitter", object, EMITTER_TOUCHES, function()
            object:setValue(EMITTER, {
                burst = chosen.burst :: number,
                every = chosen.every :: number,
                spot = asList(object:toLocal(catch.point)),
                side = asList(object:toLocalDirection(catch.normal)),
            })
            object:addTag(EMITTER)
            nextBurstAt[object.id] = nil
        end)
    end
end)

Tools.onRightUse("emitter", function(player, catch)
    local object = catch.entity
    if object then
        PutBack.change(player, "Emitter: put back", object, EMITTER_TOUCHES, function()
            object:removeValue(EMITTER)
            object:removeTag(EMITTER)
        end)
    end
end)

Events.EntityRemoved:connect(function(object)
    nextBurstAt[object.id] = nil
end)

-- ============================================================
-- 5. Looking at what's tagged
-- ============================================================
-- Every second: trails that are due play again, and buttons back
-- from a save can be pressed again.

local function keepButtonsUsable()
    for _, object in Entities.withTag(BUTTON) do
        if not object.usable then
            object.usable = true
            object.useText = BUTTON_TEXT
        end
    end
end

Timers.every(LOOK_EVERY_SECONDS, function()
    keepTrailsGoing()
    keepButtonsUsable()
end)
