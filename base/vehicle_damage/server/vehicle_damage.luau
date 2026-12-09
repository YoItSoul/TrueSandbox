--!strict

-- ============================================================
-- Vehicle damage
-- ============================================================
-- Every vehicle takes damage from bullets, blasts, and blows:
--   * a wheel shot enough goes flat: it stays on, its corner sits
--     low, it drags and doesn't drive any more, and shot again or
--     driven on too long it's down to the rim,
--   * a part shot enough comes off, and the piece falls away and
--     fades,
--   * and the vehicle as a whole has health. Below half of it the
--     engine smokes, below a quarter the smoke turns black, and below
--     a tenth it catches fire and burns the rest away. When it runs
--     out, every part still on is blown off, the wheels go flat, it
--     blows up, hurting whoever is in it and near it, and what's left
--     is a burnt wreck nobody can get in.
-- The Repair tool (shared/repair.luau) puts parts back, pumps wheels
-- up, and right click fixes the whole vehicle, a wreck too.
--
-- Parts that come off are a vehicle model's own `parts` in its
-- models.toml that have a "none" choice and a point of the same name
-- marking where they are. A model named after the vehicle and the part
-- (the kart's "nose" falls as "kart_nose"), with its origin on that
-- point, is the piece that falls. Without one the part just goes.
--
-- How much each takes: models.toml's `health` is the whole vehicle's.
-- Without it, the vehicle's health is what its parts and wheels add up
-- to. A vehicle's mod says what its parts and wheels take, on the
-- server, after this mod has loaded (an optional dependency on
-- vehicle_damage loads it first):
--   Messages.post("vehicle_damage:define", {
--       model = "open_kart:kart",
--       parts = { nose = 30, engine = 60 },
--       wheels = 25,
--   })
-- It tells other mods when a vehicle is wrecked:
--   "vehicle_damage:wrecked" { vehicle = its id, model = its model }
-- and keeps each vehicle's "vehicle_health" value (0 to 1, for
-- everyone to read) up to date, so the vehicles mod's readout, or any
-- HUD, can show it.
-- ============================================================

require("../shared/repair")

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================
-- A game mode changes these from its own server script:
--   Messages.post("vehicle_damage:setup", { wreckSeconds = 0 })

local settings = {
    -- Health of each wheel and each part, unless the vehicle's mod
    -- says otherwise (1 to 10000).
    wheelHealth = 40,
    partHealth = 50,
    -- A hit this close to a part's point is a hit on that part, and
    -- the Repair tool fixes a part or wheel this close to where it
    -- aims, in meters (0.1 to 3).
    partReach = 0.6,
    repairReach = 1,
    -- How much of a crash's damage the vehicle takes, from 0 (none)
    -- to 1 (all). A crash is counted like any loose object's, by its
    -- energy, which is a lot for something as heavy as a car.
    crashShare = 0,
    -- How fast a part flies off, in meters a second (0 to 30).
    knockSpeed = 4,
    -- Pieces lie this long before they fade (0 to 600 s), and a wreck
    -- this long (0 keeps wrecks).
    pieceSeconds = 6,
    wreckSeconds = 60,
    -- Whether a vehicle below a tenth of its health catches fire and
    -- burns down, and how long that last tenth burns (1 to 120 s).
    fire = true,
    fireSeconds = 10,
    -- How far a flat tyre can be driven before it's down to the rim,
    -- in meters (1 to 10000).
    rimMeters = 200,
    -- Whether a vehicle that runs out of health blows up. Without the
    -- blast it's still a wreck.
    explode = true,
}

Messages.takeSettings("vehicle_damage:setup", settings, {
    ranges = {
        wheelHealth = { min = 1, max = 10000 },
        partHealth = { min = 1, max = 10000 },
        partReach = { min = 0.1, max = 3 },
        repairReach = { min = 0.1, max = 3 },
        crashShare = { min = 0, max = 1 },
        knockSpeed = { min = 0, max = 30 },
        pieceSeconds = { min = 0, max = 600 },
        wreckSeconds = { min = 0, max = 600 },
        fireSeconds = { min = 1, max = 120 },
        rimMeters = { min = 1, max = 10000 },
    },
})

local FADE_SECONDS = 2
local SCORCHED_BY_FIRE = 0.6 -- How black the fire leaves it, just before the blast.
local WRECKED = "vehicle_damage_wrecked"

-- ============================================================
-- 2. What each vehicle model takes
-- ============================================================

type Defined = { parts: { [string]: number }, wheels: number? }

local defined: { [string]: Defined } = {}

-- Section 3 fills this in: vehicles of a model defined after they
-- spawned take the new numbers.
local startOver: (model: string) -> ()

local function warnDefine()
    Log.warn("vehicle_damage:define needs a model, like { model = \"my_cars:buggy\", parts = { door_l = 40 }, wheels = 30 }")
end

local function healthOf(value: JsonValue?): number?
    return if typeof(value) == "number" and value > 0 then value else nil
end

Messages.listen("vehicle_damage:define", function(data: JsonValue?, _from: string)
    if typeof(data) ~= "table" then
        warnDefine()
        return
    end
    local fields = data :: { [string]: JsonValue }
    local model = fields.model
    if typeof(model) ~= "string" then
        warnDefine()
        return
    end
    local parts: { [string]: number } = {}
    if typeof(fields.parts) == "table" then
        for name, value in fields.parts :: { [string]: JsonValue } do
            parts[name] = healthOf(value)
        end
    end
    defined[model] = { parts = parts, wheels = healthOf(fields.wheels) }
    startOver(model)
end)

-- The parts of a vehicle's model that can come off: each has a "none"
-- choice and a point of its name. Gives each one's name and default.
local function partsThatComeOff(model: string): { [string]: string }
    local found: { [string]: string } = {}
    local info = Models.get(model)
    local points = Models.points(model)
    if not info then
        return found
    end
    for _, part in info.parts do
        if points[part.name] and table.find(part.choices, "none") then
            found[part.name] = part.default
        end
    end
    return found
end

-- ============================================================
-- 3. Each vehicle's health
-- ============================================================

type State = {
    vehicle: ServerEntity,
    parts: { [string]: number },
    defaults: { [string]: string },
    wheels: { number },
    flatMeters: { [number]: number },
    sparkAt: { [number]: number }, -- When each scraping rim next throws sparks.
    health: number,
    most: number,
    attacker: Person?,
}

local states: { [number]: State } = {}
-- The vehicles with something to do on the physics step (section 8):
-- smoke, fire, a flat tyre or a rim, or an engine that's out. A whole,
-- quiet vehicle isn't looked at on the step, so parked cars cost the
-- server nothing. Section 8 fills in wake.
local awake: { [number]: boolean } = {}
local wake: (id: number) -> ()

local function wheelCount(vehicle: ServerEntity): number
    local wheels = vehicle.wheels
    return if wheels then #wheels else 0
end

local function fullState(vehicle: ServerEntity): State
    local given = defined[vehicle.model]
    local defaults = partsThatComeOff(vehicle.model)
    local state: State = { vehicle = vehicle, parts = {}, defaults = defaults, wheels = {}, flatMeters = {}, sparkAt = {}, health = 0, most = 0 }
    local sum = 0
    for name in defaults do
        state.parts[name] = if given and given.parts[name] then given.parts[name] else settings.partHealth
        sum += state.parts[name]
    end
    for index = 1, wheelCount(vehicle) do
        state.wheels[index] = if given and given.wheels then given.wheels else settings.wheelHealth
        sum += state.wheels[index]
    end
    local info = Models.get(vehicle.model)
    state.most = if info and info.health then info.health else sum
    state.health = state.most
    return state
end

local function stateOf(vehicle: ServerEntity): State
    local state = states[vehicle.id]
    if not state then
        state = fullState(vehicle)
        states[vehicle.id] = state
    end
    return state
end

-- What share of its health it has left, to a whole percent, so a
-- graze doesn't send a new value to every player.
local HEALTH_VALUE = "vehicle_health"

local function publishHealth(vehicle: ServerEntity, state: State)
    local share = if state.most > 0 then math.clamp(state.health / state.most, 0, 1) else 0
    local rounded = math.round(share * 100) / 100
    if vehicle:isValid() and vehicle:getValue(HEALTH_VALUE) ~= rounded then
        vehicle:setValue(HEALTH_VALUE, rounded, { visibleTo = "everyone" })
    end
end

-- A new vehicle starts at full health. Another mod may have removed it
-- the moment it spawned.
Events.EntitySpawned:connect(function(entity)
    if entity:isValid() and entity.isVehicle then
        publishHealth(entity, stateOf(entity))
        -- Another mod may have hurt it or let a tyre down already.
        wake(entity.id)
    end
end)

-- Section 8 fills this in: a removed vehicle's smoke stops.
local stopShowing: (id: number) -> ()

Events.EntityRemoved:connect(function(entity)
    states[entity.id] = nil
    awake[entity.id] = nil
    stopShowing(entity.id)
end)

-- Only an unhurt vehicle starts over, so a define never heals one.
startOver = function(model: string)
    for _, entity in Entities.all() do
        local state = states[entity.id]
        if entity.model == model and state and state.health >= state.most then
            states[entity.id] = nil
            publishHealth(entity, stateOf(entity))
            wake(entity.id)
        end
    end
end

-- ============================================================
-- 4. Parts coming off
-- ============================================================

local function playBreak(surface: string, at: vector, caption: string)
    local sounds = Sounds.getSurfaceSounds(surface)
    local sound = sounds.breaking or sounds.impactHeavy or sounds.impact
    if sound then
        Sounds.play(sound, { position = at, caption = caption })
    end
end

local function fadeLater(piece: ServerEntity, seconds: number)
    Timers.after(seconds, function()
        if piece:isValid() then
            piece:fadeOut(FADE_SECONDS)
        end
    end)
end

-- A part named "engine" is the vehicle's engine: the more it's hurt,
-- the less it pulls (vehicle.enginePower), from all of it at full
-- health down to WEAKEST just before it comes off, and with it off the
-- engine stops (vehicle.engineOn). Repair puts both back.
local ENGINE = "engine"
local WEAKEST = 0.3

local function weakenEngine(vehicle: ServerEntity, health: number, full: number)
    local share = if full > 0 then math.clamp(health / full, 0, 1) else 1
    vehicle.enginePower = WEAKEST + (1 - WEAKEST) * share
end

local function restoreEngine(vehicle: ServerEntity)
    vehicle.enginePower = 1
    vehicle.engineOn = true
end

-- Takes a part off, and throws its piece (when the model has one)
-- along `away`, from where it was.
local function knockOff(vehicle: ServerEntity, part: string, away: vector)
    local at = vehicle:pointPosition(part)
    vehicle:setPart(part, "none")
    if part == ENGINE then
        vehicle.engineOn = false
    end
    playBreak("metal", at, "Metal tears")
    local pieceModel = vehicle.model .. "_" .. part
    if not Models.get(pieceModel) then
        return
    end
    local piece = Entities.spawn(pieceModel, at, { rotation = vehicle.rotation })
    -- It starts inside the vehicle's shape, so it mustn't catch on it.
    Physics.noCollide(piece, vehicle)
    piece.velocity = vehicle.velocity + away * settings.knockSpeed
    piece.scorch = vehicle.scorch
    fadeLater(piece, settings.pieceSeconds)
end

local function isOn(vehicle: ServerEntity, part: string): boolean
    return vehicle.parts[part] ~= "none"
end

-- The part a hit at `at` lands on: the nearest one still on, within
-- reach of its point.
local function partAt(vehicle: ServerEntity, state: State, at: vector, reach: number, wantOn: boolean): string?
    local nearest: string? = nil
    local nearestDistance = reach
    for name in state.defaults do
        local distance = vector.magnitude(vehicle:pointPosition(name) - at)
        if isOn(vehicle, name) == wantOn and distance <= nearestDistance then
            nearest = name
            nearestDistance = distance
        end
    end
    return nearest
end

-- ============================================================
-- 5. Flat tyres and rims
-- ============================================================
-- A tyre shot enough goes flat. Shot again, or driven on for
-- rimMeters, it's down to the rim, which throws sparks.

local RIM_SPARKS = "rim_sparks"
local RIM_SCRAPE = "rim_scrape" -- A few sparks at a time, while a rim rolls.

local function tyreOf(vehicle: ServerEntity, index: number): VehicleTyre?
    local wheels = vehicle.wheels
    return if wheels and wheels[index] then wheels[index].tyre else nil
end

local function flatten(vehicle: ServerEntity, index: number)
    if tyreOf(vehicle, index) ~= "whole" then
        return
    end
    vehicle:setWheelTyre(index, "flat")
    playBreak("rubber", vehicle:toWorld((vehicle.wheels :: { VehicleWheelState })[index].position), "A tyre bursts")
end

local function downToRim(vehicle: ServerEntity, index: number)
    if tyreOf(vehicle, index) ~= "flat" then
        return
    end
    vehicle:setWheelTyre(index, "rim")
    local at = vehicle:toWorld((vehicle.wheels :: { VehicleWheelState })[index].position)
    Effects.play(RIM_SPARKS, at)
    playBreak("metal", at, "A rim grinds")
end

-- A rim rolling on hard ground throws sparks from where it touches,
-- every SPARK_EVERY seconds while the vehicle moves faster than a walk.
-- Grass, dirt and the like give none.
local SPARK_EVERY = 0.12
local SPARKS_ABOVE = 2 -- Meters a second.
local SOFT = { grass = true, dirt = true, sand = true, mud = true, snow = true, water = true, fabric = true, flesh = true, cardboard = true, rubber = true }
local DOWN = vector.create(0, -1, 0)

local function scrapeRim(vehicle: ServerEntity, state: State, index: number, wheel: VehicleWheelState, now: number)
    if not wheel.inContact or SOFT[wheel.surface or ""] or now < (state.sparkAt[index] or 0) then
        return
    end
    state.sparkAt[index] = now + SPARK_EVERY
    local down = vehicle:toWorldDirection(DOWN)
    Effects.play(RIM_SCRAPE, vehicle:toWorld(wheel.position) + down * wheel.radius, { normal = -down })
end

-- Every step a flat tyre goes as far as the vehicle does, and a rim
-- on hard ground sparks.
local function wearFlats(vehicle: ServerEntity, state: State, seconds: number)
    local speed = vector.magnitude(vehicle.velocity)
    local now = Timers.now()
    for index, wheel in vehicle.wheels or {} do
        if wheel.tyre == "flat" then
            state.flatMeters[index] = (state.flatMeters[index] or 0) + speed * seconds
            if state.flatMeters[index] >= settings.rimMeters then
                downToRim(vehicle, index)
            end
        elseif wheel.tyre == "rim" and speed > SPARKS_ABOVE then
            scrapeRim(vehicle, state, index, wheel, now)
        end
    end
end

-- ============================================================
-- 6. Wrecks
-- ============================================================

local function isWrecked(vehicle: ServerEntity): boolean
    return vehicle:getValue(WRECKED) == true
end

-- Out of health: every part flies off, the wheels go flat, it blows up,
-- and whoever's still in it is put out.
local function wreck(vehicle: ServerEntity, attacker: Person?)
    if not vehicle:isValid() or isWrecked(vehicle) then
        return
    end
    vehicle:setValue(WRECKED, true)
    vehicle.scorch = 1
    local state = stateOf(vehicle)
    local middle = vehicle:toWorld(vehicle.bounds.center)
    for name in state.defaults do
        if isOn(vehicle, name) then
            knockOff(vehicle, name, vector.normalize(vehicle:pointPosition(name) - middle + vector.create(0, 0.5, 0)))
        end
    end
    for index = 1, wheelCount(vehicle) do
        flatten(vehicle, index)
        downToRim(vehicle, index)
    end
    if settings.explode then
        Damage.explode({ position = middle, preset = "rocket", owner = attacker })
    end
    vehicle.seats = {}
    Messages.post("vehicle_damage:wrecked", { vehicle = vehicle.id, model = vehicle.model })
    if settings.wreckSeconds > 0 then
        Timers.after(settings.wreckSeconds, function()
            -- Unless someone repaired it in the meantime.
            if vehicle:isValid() and isWrecked(vehicle) then
                vehicle:fadeOut(FADE_SECONDS)
            end
        end)
    end
end

-- ============================================================
-- 7. Taking hits
-- ============================================================

local function hitPart(vehicle: ServerEntity, state: State, hit: EntityHit)
    local part = partAt(vehicle, state, hit.point, settings.partReach, true)
    if not part then
        return
    end
    state.parts[part] -= hit.damage
    if part == ENGINE then
        weakenEngine(vehicle, state.parts[part], fullState(vehicle).parts[part])
    end
    if state.parts[part] <= 0 then
        knockOff(vehicle, part, hit.direction)
    end
end

local function hitWheel(vehicle: ServerEntity, state: State, index: number, damage: number)
    if not state.wheels[index] then
        return
    elseif state.wheels[index] <= 0 then
        downToRim(vehicle, index)
        return
    end
    state.wheels[index] -= damage
    if state.wheels[index] <= 0 then
        flatten(vehicle, index)
    end
end

-- A crash is heard by how hard it was. The engine measures a vehicle's
-- crashes like any loose object's, as "prop" hits whose damage grows
-- with the crash's energy, and plays the impact sound of the vehicle's
-- surface. A vehicle whose surface has none gets our knock, or our
-- crash for a hard hit, louder the harder it was.
local CRASH_LIGHT = "vehicle_damage:crash_light"
local CRASH_HEAVY = "vehicle_damage:crash_heavy"
local HEAVY_CRASH = 40 -- damage, a crash of about 400 joules
local hasOwnImpact: { [string]: boolean } = {}

local function surfaceHasImpact(vehicle: ServerEntity): boolean
    local model = vehicle.model
    local known = hasOwnImpact[model]
    if known == nil then
        local info = Models.get(model)
        local sounds = Sounds.getSurfaceSounds(if info and info.surface then info.surface else "default")
        known = sounds.impact ~= nil or sounds.impactHeavy ~= nil
        hasOwnImpact[model] = known
    end
    return known
end

local function soundCrash(vehicle: ServerEntity, damage: number)
    if surfaceHasImpact(vehicle) then
        return
    end
    local volume = math.clamp(0.3 + 0.3 * math.log10(1 + damage), 0.3, 1)
    local sound = if damage >= HEAVY_CRASH then CRASH_HEAVY else CRASH_LIGHT
    Sounds.play(sound, { position = vehicle.position, volume = volume, caption = "A vehicle crashes" })
end

Events.EntityHit:connect(function(hit)
    local vehicle = hit.entity
    if not vehicle.isVehicle or isWrecked(vehicle) then
        return
    end
    if hit.kind == "prop" then
        soundCrash(vehicle, hit.damage)
    end
    local damage = if hit.kind == "prop" then hit.damage * settings.crashShare else hit.damage
    if damage <= 0 then
        return
    end
    local state = stateOf(vehicle)
    state.attacker = hit.attacker or state.attacker
    if hit.wheel then
        hitWheel(vehicle, state, hit.wheel, damage)
    elseif hit.kind ~= "prop" then
        hitPart(vehicle, state, hit)
    end
    state.health -= damage
    publishHealth(vehicle, state)
    wake(vehicle.id)
    if state.health <= 0 then
        -- Blown up once this hit is done with, not from inside it.
        Timers.after(0, function()
            wreck(vehicle, hit.attacker)
        end)
    end
end)

-- ============================================================
-- 8. Smoke and fire
-- ============================================================
-- A hurt vehicle shows it: smoke from its engine below half health,
-- black smoke below a quarter, and below a tenth a fire that burns the
-- rest of its health away over fireSeconds, so whoever is in it has
-- time to get out before the blast. Whoever hurt it last is the one
-- who blew it up. The smoke and fire come from the model's "engine"
-- point, or the middle of its roof without one, and play again while
-- they last, like Base's burning barrel.

local SMOKE_BELOW = 0.5
local BLACK_SMOKE_BELOW = 0.25
local FIRE_BELOW = 0.1
local SMOKE = "engine_smoke"
local BLACK_SMOKE = "engine_smoke_black"
local FIRE = "engine_fire"
local SMOKE_EVERY = 3 -- Seconds: the smoke plays for 4.
local FIRE_EVERY = 0.6 -- Seconds: the flame plays for 0.75.
local SEEN_FROM = 300 -- Meters: smoke and fire show from farther than a bullet hole's 100.

type Showing = { name: string, handle: EffectHandle, nextAt: number }

local smoking: { [number]: Showing } = {}
local burning: { [number]: number } = {}

local function engineSpot(vehicle: ServerEntity): vector
    if Models.points(vehicle.model).engine ~= nil then
        return vehicle:pointPosition("engine")
    end
    local box = vehicle.bounds
    return vehicle:toWorld(box.center + vector.create(0, box.size.y / 2, 0))
end

local function smokeFor(share: number): string?
    if share < BLACK_SMOKE_BELOW then
        return BLACK_SMOKE
    elseif share < SMOKE_BELOW then
        return SMOKE
    end
    return nil
end

local function stopSmoke(id: number)
    local showing = smoking[id]
    if showing then
        showing.handle:stop()
        smoking[id] = nil
    end
end

local function keepSmoking(vehicle: ServerEntity, name: string?, now: number)
    local showing = smoking[vehicle.id]
    if showing and showing.name == name and now < showing.nextAt then
        return
    end
    stopSmoke(vehicle.id)
    if name then
        local handle = Effects.play(name, engineSpot(vehicle), { attachTo = vehicle, reach = SEEN_FROM })
        smoking[vehicle.id] = { name = name, handle = handle, nextAt = now + SMOKE_EVERY }
    end
end

local function keepBurning(vehicle: ServerEntity, state: State, seconds: number, now: number)
    state.health -= state.most * FIRE_BELOW / settings.fireSeconds * seconds
    publishHealth(vehicle, state)
    -- It blackens in tenths as it burns, so the field changes only now and then.
    local burnt = 1 - math.max(state.health, 0) / (state.most * FIRE_BELOW)
    local scorch = math.floor(burnt * 10) / 10 * SCORCHED_BY_FIRE
    if scorch > vehicle.scorch then
        vehicle.scorch = scorch
    end
    if now >= (burning[vehicle.id] or 0) then
        burning[vehicle.id] = now + FIRE_EVERY
        Effects.play(FIRE, engineSpot(vehicle), { attachTo = vehicle, reach = SEEN_FROM })
    end
    if state.health <= 0 then
        burning[vehicle.id] = nil
        wreck(vehicle, state.attacker)
    end
end

stopShowing = function(id: number)
    stopSmoke(id)
    burning[id] = nil
end

-- Whether a vehicle has nothing to do on the step: no smoke or fire to
-- keep up, every tyre whole, and its engine in (or none to lose).
local function isQuiet(state: State): boolean
    local vehicle = state.vehicle
    local share = if state.most > 0 then state.health / state.most else 1
    if smoking[vehicle.id] or burning[vehicle.id] or smokeFor(share) then
        return false
    end
    if state.defaults[ENGINE] and not isOn(vehicle, ENGINE) then
        return false
    end
    for _, wheel in vehicle.wheels or {} do
        if wheel.tyre ~= "whole" then
            return false
        end
    end
    return true
end

local stepListener: Connection? = nil

local function step(seconds: number)
    local now = Timers.now()
    for id in awake do
        local state = states[id]
        local vehicle = if state then state.vehicle else nil
        if not state or not vehicle or not vehicle:isValid() or isWrecked(vehicle) then
            stopShowing(id)
            awake[id] = nil
            continue
        end
        wearFlats(vehicle, state, seconds)
        -- Another mod (like vehicle_fuel) may start it; with no engine, it won't run.
        if state.defaults[ENGINE] and not isOn(vehicle, ENGINE) and vehicle.engineOn then
            vehicle.engineOn = false
        end
        local share = if state.most > 0 then state.health / state.most else 1
        keepSmoking(vehicle, smokeFor(share), now)
        if settings.fire and share < FIRE_BELOW and share > 0 then
            keepBurning(vehicle, state, seconds, now)
        else
            burning[id] = nil
        end
        if isQuiet(state) then
            awake[id] = nil
        end
    end
    if next(awake) == nil and stepListener then
        stepListener:disconnect()
        stepListener = nil
    end
end

wake = function(id: number)
    awake[id] = true
    if not stepListener then
        stepListener = Events.FixedUpdate:connect(step)
    end
end

-- Another mod can let a tyre down (setWheelTyre), take the engine out
-- (setPart) or start it without one, with no hit, and the game has no
-- signal for those. So every quiet vehicle is looked at again every
-- LOOK_AGAIN seconds: far less than looking at each one every step.
local LOOK_AGAIN = 0.5

Timers.every(LOOK_AGAIN, function()
    for id, state in states do
        local vehicle = state.vehicle
        if not awake[id] and vehicle:isValid() and not isWrecked(vehicle) and not isQuiet(state) then
            wake(id)
        end
    end
end)

-- ============================================================
-- 9. Repairing
-- ============================================================

local function fixPart(vehicle: ServerEntity, state: State, part: string)
    local full = fullState(vehicle)
    vehicle:setPart(part, state.defaults[part])
    state.health = math.min(state.most, state.health + full.parts[part] - math.max(state.parts[part], 0))
    state.parts[part] = full.parts[part]
    if part == ENGINE then
        restoreEngine(vehicle)
    end
end

local function fixWheel(vehicle: ServerEntity, state: State, index: number)
    local full = fullState(vehicle)
    vehicle:setWheelTyre(index, "whole")
    state.health = math.min(state.most, state.health + full.wheels[index] - math.max(state.wheels[index], 0))
    state.wheels[index] = full.wheels[index]
    state.flatMeters[index] = nil
end

-- The flat wheel nearest `at`, within reach.
local function flatWheelAt(vehicle: ServerEntity, at: vector): number?
    local nearest: number? = nil
    local nearestDistance = settings.repairReach
    for index, wheel in vehicle.wheels or {} do
        local distance = vector.magnitude(vehicle:toWorld(wheel.position) - at)
        if wheel.isFlat and distance <= nearestDistance then
            nearest = index
            nearestDistance = distance
        end
    end
    return nearest
end

local function playFixed(at: vector)
    local sounds = Sounds.getSurfaceSounds("metal")
    local sound = sounds.impact or sounds.impactHeavy
    if sound then
        Sounds.play(sound, { position = at, caption = "Something is fixed" })
    end
end

Tools.onUse("repair", function(_player, catches)
    local vehicle = catches[1].entity
    if not vehicle or not vehicle.isVehicle or isWrecked(vehicle) then
        return
    end
    local state = stateOf(vehicle)
    local at = catches[1].point
    local part = partAt(vehicle, state, at, settings.repairReach, false)
    local wheel = flatWheelAt(vehicle, at)
    if part then
        fixPart(vehicle, state, part)
    elseif wheel then
        fixWheel(vehicle, state, wheel)
    else
        return
    end
    publishHealth(vehicle, state)
    wake(vehicle.id)
    playFixed(at)
end)

-- Right click: as good as new, a wreck too.
Tools.onRightUse("repair", function(_player, catch)
    local vehicle = catch.entity
    if not vehicle or not vehicle.isVehicle then
        return
    end
    local state = fullState(vehicle)
    states[vehicle.id] = state
    publishHealth(vehicle, state)
    wake(vehicle.id)
    for part, default in state.defaults do
        vehicle:setPart(part, default)
    end
    restoreEngine(vehicle)
    vehicle.scorch = 0
    for index = 1, wheelCount(vehicle) do
        vehicle:setWheelTyre(index, "whole")
    end
    if isWrecked(vehicle) then
        vehicle:setValue(WRECKED, nil)
        vehicle.seats = nil
    end
    playFixed(catch.point)
end)

return {}
