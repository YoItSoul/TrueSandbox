--!strict

-- ============================================================
-- Emergency lights
-- ============================================================
-- Light bars and sirens for police cars, ambulances and fire trucks.
-- The engine flashes a vehicle's lights on every screen; this mod says
-- which flash, in stages the driver steps through:
--   1. Settings: sirens on or off, how far they carry, how loud.
--   2. Each model's stages: a mod defines them, or a vehicle with
--      lights named emergency_a and emergency_b gets ours.
--   3. Each vehicle: its stage and tone, its lights, and its siren.
--   4. The manual siren and the air horn, while a key is held.
--   5. The driver's keys, and asking the other mods first.
--
-- Every flash is set with a phase, so it keeps time with the game's
-- clock: two cars' light bars flash in step, and setting a stage again
-- changes nothing.
--
-- Other mods' side of it:
--   post   "emergency_lights:define" { model, stages, tones? }: section 2
--   post   "emergency_lights:setup"  { sirens, reach, volume }: section 1
--   listen "emergency_lights:using"  { player, vehicle, what,
--                                      allowed = true }: section 5,
--                                      a Messages.ask: set allowed =
--                                      false (and a reason) to say no.
-- Each vehicle's "emergency_lights_stage" value says its stage (left
-- out when off), for a HUD to show.
-- ============================================================

local Shared = require("../shared/emergency_lights")
local TONES = Shared.TONES

-- ============================================================
-- 1. Settings
-- ============================================================

local settings = {
    sirens = true, -- false keeps every siren and air horn quiet; the lights still flash.
    reach = 400, -- How far a siren carries, in meters (50 to 2000).
    volume = 1, -- How loud sirens and the air horn are (0 to 1).
}

Messages.takeSettings("emergency_lights:setup", settings, {
    ranges = {
        reach = { min = 50, max = 2000 },
        volume = { min = 0, max = 1 },
    },
})

-- ============================================================
-- 2. Each model's stages
-- ============================================================
-- A vehicle's mod gives its stages, in order, each with the flash of
-- every light it uses, and whether the siren sounds:
--   Messages.post("emergency_lights:define", {
--       model = "police_pack:cruiser",
--       stages = {
--           { lights = { bar_red = { 0.5, 0.5 }, bar_blue = { times = { 0.5, 0.5 }, phase = 0.5 } } },
--           { lights = { bar_red = { 0.1, 0.1 }, bar_blue = { times = { 0.1, 0.1 }, phase = 0.1 }, takedown = true }, siren = true },
--       },
--       tones = { "wail", "yelp" },
--   })
-- A light is true (steady), a list of seconds on then off, or
-- { times, phase }, its phase shifting it along the flash so two
-- lights take turns. tones are the siren tones the tone key goes
-- through, from Shared.TONES, all of them if left out.

type Flash = boolean | { number } | LightFlash
type Stage = { lights: { [string]: Flash }, siren: boolean }
type Model = { stages: { Stage }, tones: { string } }

local models: { [string]: Model } = {}

-- Ours, for a vehicle with lights named emergency_a and emergency_b:
-- a slow swap for the first stage, and a quick double flash with the
-- siren for the second.
local OURS: Model = {
    stages = {
        {
            lights = {
                emergency_a = { 0.4, 0.4, phase = 0 },
                emergency_b = { 0.4, 0.4, phase = 0.4 },
            },
            siren = false,
        },
        {
            lights = {
                emergency_a = { 0.07, 0.07, 0.07, 0.39, phase = 0 },
                emergency_b = { 0.07, 0.07, 0.07, 0.39, phase = 0.3 },
            },
            siren = true,
        },
    },
    tones = TONES,
}

local LONGEST_FLASH = 16
local SHORTEST_TIME = 0.02
local LONGEST_TIME = 10

-- A message's table as fields by name, empty if it isn't one.
local function fieldsOf(value: JsonValue?): { [string]: JsonValue }
    return if type(value) == "table" then value :: { [string]: JsonValue } else {}
end

local function timesFrom(value: JsonValue?): { number }?
    if type(value) ~= "table" then
        return nil
    end
    local list = value :: { JsonValue }
    if #list < 2 or #list > LONGEST_FLASH then
        return nil
    end
    local times = {}
    for _, time in list do
        if type(time) ~= "number" or time < SHORTEST_TIME or time > LONGEST_TIME then
            return nil
        end
        table.insert(times, time)
    end
    return times
end

-- A light's flash from a define message, or nil if it doesn't read.
-- A flash without a phase is given phase 0, so it keeps the clock too.
local function flashFrom(value: JsonValue?): Flash?
    if value == true then
        return true
    end
    local times = timesFrom(value)
    local phase = 0
    if not times and type(value) == "table" then
        local fields = value :: { [string]: JsonValue }
        times = timesFrom(fields.times)
        phase = if type(fields.phase) == "number" then math.clamp(fields.phase, 0, 160) else 0
    end
    if not times then
        return nil
    end
    local flash: LightFlash = { phase = phase }
    for index, time in times do
        flash[index] = time
    end
    return flash
end

local function stageFrom(value: JsonValue?): Stage?
    local fields = fieldsOf(value)
    local lights: { [string]: Flash } = {}
    for name, given in fieldsOf(fields.lights) do
        local flash = flashFrom(given)
        if flash == nil then
            return nil
        end
        lights[name] = flash
    end
    return { lights = lights, siren = fields.siren == true }
end

local function stagesFrom(value: JsonValue?): { Stage }?
    if type(value) ~= "table" then
        return nil
    end
    local stages: { Stage } = {}
    for _, each in value :: { JsonValue } do
        local stage = stageFrom(each)
        if not stage then
            return nil
        end
        table.insert(stages, stage)
    end
    return if #stages > 0 then stages else nil
end

local function tonesFrom(value: JsonValue?): { string }
    local tones = {}
    if type(value) == "table" then
        for _, tone in value :: { JsonValue } do
            if type(tone) == "string" and table.find(TONES, tone) then
                table.insert(tones, tone)
            end
        end
    end
    return if #tones > 0 then tones else TONES
end

Messages.listen("emergency_lights:define", function(data: JsonValue?, _from: string)
    local fields = fieldsOf(data)
    local model = fields.model
    local stages = stagesFrom(fields.stages)
    if type(model) ~= "string" or not stages then
        Log.warn(
            "emergency_lights:define needs a model and its stages, like { model = \"my_cars:cruiser\", stages = { { lights = { bar = { 0.3, 0.3 } } } } }, each flash 2 to 16 times from 0.02 to 10 seconds"
        )
        return
    end
    models[model] = { stages = stages, tones = tonesFrom(fields.tones) }
end)

local function hasLight(vehicle: ServerEntity, name: string): boolean
    local lights = vehicle.lights
    return lights ~= nil and lights[name] ~= nil
end

-- The stages a vehicle has: its model's, or ours if it has our two
-- lights, or none.
local function modelOf(vehicle: ServerEntity): Model?
    local defined = models[vehicle.model]
    if defined then
        return defined
    end
    return if hasLight(vehicle, "emergency_a") and hasLight(vehicle, "emergency_b") then OURS else nil
end

-- ============================================================
-- 3. Each vehicle
-- ============================================================

local STAGE_VALUE = "emergency_lights_stage"
local SIREN_CAPTION = "Siren"
local HORN_CAPTION = "Air horn"

type Unit = {
    vehicle: ServerEntity,
    stage: number, -- 0 is off.
    tone: number,
    siren: SoundHandle?,
    sirenTone: string?,
    manual: SoundHandle?,
    manualBy: string?, -- The match id of whoever holds the manual siren's key.
    manualSpin: number, -- How fast the manual siren turns, 0 to 1.
    sentSpin: number,
    horn: SoundHandle?,
    hornBy: string?,
}

local units: { [number]: Unit } = {}
-- Units are looked at each tick only while there are any (below).
local followUnits: () -> ()

local function unitOf(vehicle: ServerEntity): Unit
    local known = units[vehicle.id]
    if known then
        return known
    end
    local fresh: Unit = { vehicle = vehicle, stage = 0, tone = 1, manualSpin = 0, sentSpin = 0 }
    units[vehicle.id] = fresh
    followUnits()
    return fresh
end

local function stopSound(sound: SoundHandle?): nil
    if sound then
        sound:stop()
    end
    return nil
end

local function play(unit: Unit, name: string, caption: string): SoundHandle
    return Sounds.play(`emergency_lights:{name}`, {
        follow = unit.vehicle,
        looping = true,
        reach = settings.reach,
        volume = settings.volume,
        caption = caption,
    })
end

-- Sets every light any stage uses: the current stage's to their flash,
-- the rest off. Lights the vehicle doesn't have are skipped.
local function showLights(unit: Unit, model: Model)
    local current = model.stages[unit.stage]
    local wanted: { [string]: Flash } = {}
    for _, stage in model.stages do
        for name in stage.lights do
            if hasLight(unit.vehicle, name) then
                wanted[name] = if current then current.lights[name] or false else false
            end
        end
    end
    if next(wanted) then
        unit.vehicle:setLights(wanted)
    end
end

-- The siren sounds in a stage that has one, in the vehicle's tone.
local function soundSiren(unit: Unit, model: Model)
    local current = model.stages[unit.stage]
    local tone = model.tones[unit.tone] or model.tones[1]
    local wanted = if current and current.siren and settings.sirens then tone else nil
    if wanted == unit.sirenTone then
        return
    end
    unit.siren = stopSound(unit.siren)
    unit.sirenTone = wanted
    if wanted then
        unit.siren = play(unit, wanted, SIREN_CAPTION)
    end
end

local function show(unit: Unit)
    local model = modelOf(unit.vehicle)
    if not model then
        return
    end
    showLights(unit, model)
    soundSiren(unit, model)
    unit.vehicle:setValue(STAGE_VALUE, if unit.stage > 0 then unit.stage else nil, { visibleTo = "everyone" })
end

local function switchOff(unit: Unit)
    unit.stage = 0
    unit.manualBy = nil
    unit.hornBy = nil
    unit.horn = stopSound(unit.horn)
    show(unit)
end

Events.EntityRemoved:connect(function(entity)
    local unit = units[entity.id]
    if unit then
        stopSound(unit.siren)
        stopSound(unit.manual)
        stopSound(unit.horn)
        units[entity.id] = nil
    end
end)

-- A wreck's lights and sirens go dark.
Messages.listen("vehicle_damage:wrecked", function(data: JsonValue?, _from: string)
    local fields = fieldsOf(data)
    local unit = if type(fields.vehicle) == "number" then units[fields.vehicle] else nil
    if unit then
        switchOff(unit)
    end
end)

-- ============================================================
-- 4. The manual siren and the air horn
-- ============================================================
-- Held, the manual siren winds up like one turned by hand, its note
-- rising; let go, it winds down and stops. Its pitch goes out ten
-- times a second, not every step, and only when it changed enough to
-- hear.

local SPIN_UP = 0.7 -- How much of its full speed it gains a second.
local SPIN_DOWN = 0.35 -- And loses, once let go.
local SLOWEST_PITCH = 0.35
local PITCH_EVERY = 0.1
local PITCH_STEP = 0.02

local function windManual(unit: Unit, seconds: number)
    local isHeld = unit.manualBy ~= nil and settings.sirens
    unit.manualSpin = math.clamp(unit.manualSpin + (if isHeld then SPIN_UP else -SPIN_DOWN) * seconds, 0, 1)
    if unit.manualSpin == 0 then
        unit.manual = stopSound(unit.manual)
        return
    end
    local manual = unit.manual or play(unit, "manual", SIREN_CAPTION)
    unit.manual = manual
    if math.abs(unit.manualSpin - unit.sentSpin) >= PITCH_STEP or unit.manualSpin == 1 then
        unit.sentSpin = unit.manualSpin
        manual.pitch = SLOWEST_PITCH + (1 - SLOWEST_PITCH) * unit.manualSpin
        manual.volume = settings.volume * unit.manualSpin
    end
end

local function soundHorn(unit: Unit)
    local isHeld = unit.hornBy ~= nil and settings.sirens
    if isHeld and not unit.horn then
        unit.horn = play(unit, "air_horn", HORN_CAPTION)
    elseif not isHeld then
        unit.horn = stopSound(unit.horn)
    end
end

-- ============================================================
-- 5. The driver's keys
-- ============================================================
-- Only whoever sits in a driver's seat uses them, and every mod is
-- asked first with Messages.ask, handed the same table in turn:
--   { player = match id, vehicle = id, what, allowed = true }
-- what is "stage", "tone", "manual" or "horn". A mod that sets
-- allowed = false says no, and its reason is what the driver's told.
-- That's how a game mode keeps the lights for its police.

local CANT_USE = "You can't use the emergency lights: a mod on this server stopped it."
local LONGEST_REASON = 120

local function drivenBy(player: ServerPlayer): ServerEntity?
    local seat = player.seat :: ServerEntity?
    local number = player.seatNumber
    if not seat or not number or not seat.isVehicle then
        return nil
    end
    local seats = seat.seats
    return if seats[number] and seats[number].drives then seat else nil
end

local function mayUse(player: ServerPlayer, vehicle: ServerEntity, what: string): boolean
    local answer = Messages.ask("emergency_lights:using", {
        player = player.matchId,
        vehicle = vehicle.id,
        what = what,
        allowed = true,
    })
    if answer and answer.allowed == true then
        return true
    end
    local reason = if answer and type(answer.reason) == "string" then answer.reason else CANT_USE
    Net.sendTo(Shared.Refused, player, { reason = string.sub(reason, 1, LONGEST_REASON) })
    return false
end

Net.listen(Shared.Ask, function(player, request)
    local vehicle = drivenBy(player)
    local model = if vehicle then modelOf(vehicle) else nil
    if not vehicle or not model or (request.what ~= "stage" and request.what ~= "tone") then
        return
    end
    if not mayUse(player, vehicle, request.what) then
        return
    end
    local unit = unitOf(vehicle)
    if request.what == "stage" then
        unit.stage = (unit.stage + 1) % (#model.stages + 1)
    else
        unit.tone = unit.tone % #model.tones + 1
    end
    show(unit)
end)

Net.listen(Shared.Hold, function(player, request)
    local vehicle = drivenBy(player)
    local held = if request.what == "manual" or request.what == "horn" then request.what else nil
    if not vehicle or not held or not modelOf(vehicle) then
        return
    end
    local unit = unitOf(vehicle)
    local by = if request.down and mayUse(player, vehicle, held) then player.matchId else nil
    if held == "manual" then
        unit.manualBy = by
    else
        unit.hornBy = by
    end
end)

-- Whoever holds a key and leaves the driver's seat lets go of it.
local function stillHolds(unit: Unit, matchId: string?): string?
    local player = if matchId then Players.get(matchId) else nil
    return if player and drivenBy(player) == unit.vehicle then matchId else nil
end

local sincePitch = 0

local tickListener: Connection? = nil

local function everyTick(seconds: number)
    sincePitch += seconds
    local pitchStep = sincePitch >= PITCH_EVERY
    if pitchStep then
        sincePitch = 0
    end
    for id, unit in units do
        if not unit.vehicle:isValid() then
            units[id] = nil
            continue
        end
        unit.manualBy = stillHolds(unit, unit.manualBy)
        unit.hornBy = stillHolds(unit, unit.hornBy)
        soundHorn(unit)
        if pitchStep and (unit.manualBy or unit.manual) then
            windManual(unit, PITCH_EVERY)
        end
    end
    if next(units) == nil and tickListener then
        tickListener:disconnect()
        tickListener = nil
    end
end

function followUnits()
    if not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

return {}
