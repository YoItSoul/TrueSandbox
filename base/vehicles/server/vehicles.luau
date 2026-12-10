--!strict

-- ============================================================
-- Vehicles: getting in, changing seats, getting out, and driving
-- ============================================================
-- A vehicle is any model with kind = "vehicle" in its models.toml. Its
-- seats are listed there too (vehicle.seats), each with where it is and
-- whether it's the driver's. They're the engine's own use seats, so
-- use gets you in and out like any seat, and anyone seated with
-- player:sit(vehicle, seatNumber) rides too. Every physics step the
-- server turns the driver's
-- movement keys (player.moveInput) into vehicle:drive({ throttle, steer,
-- handbrake }). The driver's hands are on the wheel, so their weapons are
-- put away; passengers keep theirs. Someone another mod seats with
-- player:sit drives and gets out the same way (section 2). A vehicle on
-- its side or roof can be flipped back over (section 5), and the driver
-- has a horn (section 6) and cruise control (section 4).
--
-- Other server mods change how it works with messages, so nobody needs
-- a vehicles mod of their own:
--   post "vehicles:setup"        { seatSwitching, steerSpeed,
--                                lowGear, armedDrivers, flipBack,
--                                horn, readout, cruise }: section 1
--   Events.SeatRequested            before anyone gets in or changes
--                                seats: set allowed = false and a
--                                reason the player is told. The older
--                                "vehicles:taking_seat" ask still works.
--                                Section 3.
-- ============================================================

local Shared = require("../shared/vehicles")

-- ============================================================
-- 1. Numbers you can tune, and switching seats
-- ============================================================
-- A game mode or any other server mod changes these without touching
-- this file, like
--
--   Messages.post("vehicles:setup", { seatSwitching = false })
--   Messages.post("vehicles:setup", { steerSpeed = 5, lowGear = 2 })
--
-- Any you leave out stay as they were. A value that doesn't fit is
-- left as it was, and one line in the log says so, so one typo can't
-- make every car undrivable.

local settings = {
    seatSwitching = true, -- Whether crouch and a seat's number move you to that seat.
    armedDrivers = false, -- Whether drivers keep their weapons out while they drive.
    steerSpeed = 3, -- How fast the wheel turns from straight to full lock, per second (0.1 to 20).
    stepOut = 1.6, -- No longer used: getting out finds the nearest clear spot on your side (deprecated).
    lowGear = 1.6, -- How hard the engine pulls while you hold run, like a lower gear (0 to 2).
    flipBack = true, -- Whether a vehicle on its side or roof can be flipped back over.
    horn = true, -- Whether drivers can sound the horn.
    cruise = true, -- Whether drivers can hold their speed with cruise control.
    readout = true, -- Whether drivers see their speed, and the vehicle's health (client/vehicles.luau).
}

-- Each value is taken only if it fits: the same kind, and inside its
-- range. Those that don't are named in one line of the log, so
-- whoever made the game mode can see why nothing changed.
Messages.takeSettings("vehicles:setup", settings, {
    ranges = {
        steerSpeed = { min = 0.1, max = 20 },
        stepOut = { min = 0, max = 5 },
        lowGear = { min = 0, max = 2 },
    },
    changed = function(names)
        if table.find(names, "stepOut") then
            Log.warn("vehicles:setup's stepOut no longer does anything: getting out finds the nearest clear spot on your side, as every seat does.")
        end
        if table.find(names, "readout") then
            Net.broadcast(Shared.Readout, { shown = settings.readout })
        end
    end,
})

-- The readout is drawn on each player's game, so whoever joins after
-- a game mode turned it off is told too. Shown is what they start with.
Events.PlayerJoined:connect(function(player)
    if not settings.readout then
        Net.sendTo(Shared.Readout, player, { shown = false })
    end
end)

-- ============================================================
-- 2. Who sits where
-- ============================================================

-- feetOn is the seat whose pedals the rider's feet are on, if any,
-- handsOnWheel whether we put the rider's weapons away to drive,
-- flipHeld how long they've held jump in a vehicle on its side, horn
-- the horn they're sounding, and cruise the speed cruise control holds,
-- in meters a second.
type Ride = {
    vehicle: ServerEntity,
    seat: number,
    steer: number,
    feetOn: number?,
    handsOnWheel: boolean?,
    flipHeld: number?,
    horn: SoundHandle?,
    cruise: number?,
}

local rides: { [string]: Ride } = {}

-- ------------------------------------------------------------
-- Feet on the pedals and the floor
-- ------------------------------------------------------------
-- A vehicle model with "pedal_l" and "pedal_r" points (points in its
-- models.toml) gets its driver's feet put on them, on every player's
-- game, and they follow the car (Animation.reach). Any seat can have
-- its own: "seat2_foot_l" and "seat2_foot_r" are where the feet of
-- whoever sits in seat 2 go, so a passenger's feet rest on the floor
-- instead of the sitting clip's. A seat without them keeps the clip's.

local function feetPointsOf(vehicle: ServerEntity, seat: number): (string?, string?)
    local points = Models.points(vehicle.model)
    local left, right = `seat{seat}_foot_l`, `seat{seat}_foot_r`
    if points[left] ~= nil and points[right] ~= nil then
        return left, right
    end
    local drives = vehicle.seats[seat].drives == true
    if drives and points.pedal_l ~= nil and points.pedal_r ~= nil then
        return "pedal_l", "pedal_r"
    end
    return nil, nil
end

local function placeFeet(player: ServerPlayer, ride: Ride, seat: number?)
    if ride.feetOn == seat then
        return
    end
    ride.feetOn = seat
    local left, right = nil, nil
    if seat then
        left, right = feetPointsOf(ride.vehicle, seat)
    end
    Animation.reach(player, "leftFoot", if left then { entity = ride.vehicle, point = left } else nil)
    Animation.reach(player, "rightFoot", if right then { entity = ride.vehicle, point = right } else nil)
end

local function keepFeetPlaced(player: ServerPlayer, ride: Ride)
    local left = feetPointsOf(ride.vehicle, ride.seat)
    placeFeet(player, ride, if left then ride.seat else nil)
end

-- ------------------------------------------------------------
-- Hands on the wheel
-- ------------------------------------------------------------
-- The driver puts their weapons away (player.weaponsAway): no firing,
-- reloading, or changing weapons while they drive. Moving to a
-- passenger's seat or getting out brings back the weapon they had out.
-- Passengers keep theirs. A game mode that wants armed drivers says so
-- with armedDrivers in "vehicles:setup".

local function handsOnWheel(player: ServerPlayer, ride: Ride, isOnWheel: boolean)
    if (ride.handsOnWheel == true) == isOnWheel then
        return
    end
    ride.handsOnWheel = isOnWheel
    player.weaponsAway = isOnWheel
end

local function keepHandsOnWheel(player: ServerPlayer, ride: Ride)
    local drives = ride.vehicle.seats[ride.seat].drives == true
    handsOnWheel(player, ride, drives and not settings.armedDrivers)
end

-- A horn stops when its driver lets go, gets out, or moves seats.
local function stopHorn(ride: Ride)
    if ride.horn then
        ride.horn:stop()
        ride.horn = nil
    end
end

-- A driver who's gone leaves the car braking, not rolling on.
local function endRide(matchId: string, ride: Ride)
    rides[matchId] = nil
    stopHorn(ride)
    if ride.cruise and ride.vehicle:isValid() then
        ride.vehicle:setValue("vehicles_cruise", nil)
    end
    local player = Players.get(matchId)
    if player and player:isValid() then
        placeFeet(player, ride, nil)
        handsOnWheel(player, ride, false)
    end
    if ride.vehicle:isValid() and ride.vehicle.seats[ride.seat].drives then
        ride.vehicle:drive({ brake = 1 })
    end
end

-- Something other than this mod can stand a rider up: spectating
-- does, and so can another mod. Their ride is over then, or their
-- keys would still drive a car they aren't in.
local function hasLeftSeat(player: ServerPlayer, ride: Ride): boolean
    local seat = player.seat
    return seat == nil or seat.id ~= ride.vehicle.id
end

-- Another mod can seat someone too (player:sit), or move them to
-- another seat of the same vehicle. They ride just the same as if they
-- had pressed use: their keys drive from a driver's seat, use gets
-- them out, and nobody else gets into their seat. So every step we
-- note anyone sitting in a vehicle we didn't seat, and follow anyone
-- moved to another seat.
local function noteRidesFromElsewhere()
    for _, player in Players.all() do
        local vehicle, seat = player.seat, player.seatNumber
        local ride = rides[player.matchId]
        if not (vehicle and seat and vehicle.isVehicle) then
            continue
        end
        if ride == nil or ride.vehicle.id ~= vehicle.id then
            rides[player.matchId] = {
                vehicle = vehicle :: ServerEntity,
                seat = seat,
                steer = 0,
                handsOnWheel = if ride then ride.handsOnWheel else nil,
            }
        elseif ride.seat ~= seat then
            stopHorn(ride)
            if vehicle.seats[ride.seat].drives then
                ride.vehicle:drive({ brake = 1 })
            end
            ride.seat, ride.steer = seat, 0
        end
    end
end

-- ============================================================
-- 3. Getting in, changing seats, and getting out
-- ============================================================
-- Vehicles use the engine's own seats, like any chair or turret: each
-- seat is a use seat, so use on a vehicle you look at sits you in the
-- nearest free seat you're allowed, and use again gets you out where
-- there's room (your own side first, never through a wall, at the
-- vehicle's speed), or leaves you seated and says why. Crouch and a
-- seat's number move you to another seat (client/vehicles.luau asks,
-- and player:changeSeat decides). Before anyone takes a seat, getting
-- in or changing seats, the engine asks every mod with
-- Events.SeatRequested; this mod answers for vehicles below.

local GET_IN = "Get in"
local FLIP_OVER = "Flip over"

local vehicles: { [number]: ServerEntity } = {}

local function asUseSeats(seats: { Seat<Person> }): { SeatDefinition }
    local usable: { SeatDefinition } = {}
    for _, seat in seats do
        table.insert(usable, {
            position = seat.position,
            facing = seat.facing,
            exits = seat.exits,
            drives = seat.drives,
            usable = true,
            pose = seat.pose,
        })
    end
    return usable
end

-- Another mod may have destroyed one the moment it spawned.
Events.EntitySpawned:connect(function(entity)
    if entity:isValid() and entity.isVehicle then
        entity.usable = true
        entity.useText = GET_IN
        entity.seats = asUseSeats(entity.seats)
        vehicles[entity.id] = entity
    end
end)

-- The old way to keep people out of vehicle seats still works: every
-- mod listening to "vehicles:taking_seat" is asked, with Messages.ask,
-- the same table it always got:
--   { player, vehicle, seat, from, driver, allowed = true }
-- player is their match id, vehicle the vehicle's id, seat the seat
-- they'd take, from the seat they're in now (left out when they're
-- getting in), and driver whether that seat drives. A mod that sets
-- allowed = false keeps them out, and its reason is what they're told.
-- A listener that errors says no too, so a broken rule never lets
-- everyone through. New mods answer Events.SeatRequested instead,
-- which asks about every seat, not just vehicles'.

type Answer = { [string]: JsonValue }

local function askedTheOldWay(request: SeatRequest): Answer?
    local question: Answer = {
        player = request.player.matchId,
        vehicle = request.entity.id,
        seat = request.seat,
        driver = request.drives,
        allowed = true,
    }
    if request.from then
        question.from = request.from
    end
    return Messages.ask("vehicles:taking_seat", question)
end

-- Changing seats. Crouch and a seat's number only ask, and the
-- engine decides: the seat must be free, and every mod is asked first.
Net.listen(Shared.ChangeSeat, function(player, request)
    if player.seat then
        player:changeSeat(math.floor(request.seat))
    end
end)

-- ------------------------------------------------------------
-- On its side or roof
-- ------------------------------------------------------------
-- A vehicle is tipped over when its up points less than 60 degrees
-- above level, and it has nearly stopped. Flipping it back gives it a
-- small hop off the ground and turns on the engine's own righting
-- (entity.upright: it turns a thing to stand up, and still lets it
-- turn freely about up) until it's back on its wheels, or a few
-- seconds have gone by. Then it's put back as it was. Section 5 says
-- who can.

local TIPPED = 0.5 -- How far up its up still points, at most (0.5 is 60 degrees over).
local BACK_ON_WHEELS = 0.95 -- Up points this far up again: about 18 degrees from level.
local NEARLY_STOPPED = 2 -- Meters a second.
local RIGHTING = 60 -- How hard entity.upright turns it back (0 to 100).
local HOP = 3 -- Meters a second, straight up, to lift its roof off the ground.
local MOST_RIGHTING_SECONDS = 3

type Flip = { vehicle: ServerEntity, upright: number, secondsLeft: number }

local flips: { [number]: Flip } = {}

local function upOf(vehicle: ServerEntity): vector
    return vehicle:toWorld(vector.create(0, 1, 0)) - vehicle.position
end

local function isTipped(vehicle: ServerEntity): boolean
    return upOf(vehicle).y < TIPPED and vector.magnitude(vehicle.velocity) < NEARLY_STOPPED
end

local function flipBack(vehicle: ServerEntity)
    if flips[vehicle.id] or not settings.flipBack or not isTipped(vehicle) then
        return
    end
    flips[vehicle.id] = { vehicle = vehicle, upright = vehicle.upright, secondsLeft = MOST_RIGHTING_SECONDS }
    vehicle.upright = RIGHTING
    vehicle:push(vector.create(0, vehicle.mass * HOP, 0))
end

-- It's back once it's upright and has stopped turning, so it doesn't
-- roll on over the other way.
local STILL = 1 -- Radians a second.

local function keepFlipping(deltaSeconds: number)
    for id, flip in flips do
        local vehicle = flip.vehicle
        flip.secondsLeft -= deltaSeconds
        if not vehicle:isValid() then
            flips[id] = nil
            continue
        end
        local isBack = upOf(vehicle).y > BACK_ON_WHEELS and vector.magnitude(vehicle.spin) < STILL
        if isBack or flip.secondsLeft <= 0 then
            vehicle.upright = flip.upright
            flips[id] = nil
        end
    end
end

-- While a vehicle is on its side or roof, use flips it back over
-- (section 5) instead of getting in, so its seats say no without a word.
-- With seatSwitching off, nobody moves seats, and nobody is told.
Events.SeatRequested:connect(function(request)
    local vehicle = request.entity
    if not vehicle.isVehicle then
        return
    end
    local isFlipping = request.from == nil and settings.flipBack and isTipped(vehicle)
    if isFlipping or (request.from ~= nil and not settings.seatSwitching) then
        request.allowed, request.reason = false, ""
        return
    end
    local answer = askedTheOldWay(request)
    if answer == nil or answer.allowed ~= true then
        local reason = if answer then answer.reason else nil
        request.allowed = false
        request.reason = if type(reason) == "string" then reason else nil
    end
end)

-- Use on a vehicle on its side or roof flips it back over. Getting
-- in and out is the engine's (section 3); a rider who just got out
-- still has their ride until the next step, so their use is left alone.
Events.PlayerUsed:connect(function(player, used)
    if rides[player.matchId] or player.seat then
        return
    end
    if used and used.isVehicle and settings.flipBack and isTipped(used) then
        flipBack(used)
    end
end)

-- Dying gets you out, where there's room.
Events.PlayerDied:connect(function(player)
    if rides[player.matchId] then
        player:stand()
    end
end)

Events.PlayerLeft:connect(function(player)
    local ride = rides[player.matchId]
    if ride then
        endRide(player.matchId, ride)
    end
end)

-- ============================================================
-- 4. Driving
-- ============================================================
-- Forward and back are the throttle (back brakes, then reverses), left
-- and right steer, jump pulls the handbrake for a slide, and holding run
-- drops a gear for more pull. The
-- steering eases toward where your keys point, like turning a real
-- wheel. Only a driver's seat drives.

-- Riders on their side or roof hold jump to flip back over (section 5).
local HOLD_TO_FLIP = 1 -- Seconds.

local function holdToFlip(player: ServerPlayer, ride: Ride, deltaSeconds: number)
    if not (player.moveInput.jump and isTipped(ride.vehicle)) then
        ride.flipHeld = nil
        return
    end
    local held = (ride.flipHeld or 0) + deltaSeconds
    ride.flipHeld = held
    if held >= HOLD_TO_FLIP then
        ride.flipHeld = nil
        flipBack(ride.vehicle)
    end
end

-- Cruise control. The driver presses the cruise key (client/vehicles.luau,
-- section 4), and the server holds the speed they're going: every tick
-- it works the throttle, and the brake downhill. Braking (back), the handbrake
-- (jump), or turning the wheel hard lets go, and so does the key again.
-- Holding forward speeds you up as usual, and letting go comes back to
-- the speed you set. While it's on, the vehicle's "vehicles_cruise"
-- value is that speed in km/h, for a HUD to show. A game mode turns it
-- off with cruise in "vehicles:setup".
local CRUISE_VALUE = "vehicles_cruise"
local SLOWEST_CRUISE = 2 -- Meters a second: slower than this, there's nothing to hold.
local HARD_STEER = 0.6 -- How far toward full lock lets go of it.
local THROTTLE_PER_SHORT = 2 -- Throttle for each meter a second too slow.
local BRAKE_PER_OVER = 0.3 -- Brake for each meter a second too fast...
local BRAKE_SLACK = 1 -- ...past this much, so it never fights the throttle.
local KMH = 3.6

local function forwardSpeed(vehicle: ServerEntity): number
    return vector.dot(vehicle.velocity, vehicle:toWorldDirection(vector.create(0, 0, 1)))
end

local function setCruise(player: ServerPlayer, ride: Ride, speed: number?)
    ride.cruise = speed
    ride.vehicle:setValue(CRUISE_VALUE, if speed then math.round(speed * KMH) else nil, { visibleTo = "everyone" })
    local text = if speed then `Cruise control: {math.round(speed * KMH)} km/h.` else "Cruise control off."
    Toasts.show(text, { to = player, key = CRUISE_VALUE })
end

local function lettingGo(ride: Ride, input: MoveInput): boolean
    return not settings.cruise or input.forward < 0 or input.jump or math.abs(ride.steer) > HARD_STEER or isTipped(ride.vehicle)
end

-- The throttle and brake that hold the speed.
local function holdSpeed(player: ServerPlayer, ride: Ride, input: MoveInput): (number, number?)
    local wanted = ride.cruise
    if not wanted then
        return input.forward, nil
    end
    if lettingGo(ride, input) then
        setCruise(player, ride, nil)
        return input.forward, nil
    end
    if input.forward > 0 then
        return input.forward, 0
    end
    local short = wanted - forwardSpeed(ride.vehicle)
    return math.clamp(short * THROTTLE_PER_SHORT, 0, 1), math.clamp((-short - BRAKE_SLACK) * BRAKE_PER_OVER, 0, 1)
end

Net.listen(Shared.Cruise, function(player)
    local ride = rides[player.matchId]
    if not ride or not ride.vehicle:isValid() or not ride.vehicle.seats[ride.seat].drives then
        return
    end
    if ride.cruise then
        setCruise(player, ride, nil)
        return
    end
    if not settings.cruise then
        return
    end
    local speed = forwardSpeed(ride.vehicle)
    if speed < SLOWEST_CRUISE then
        Toasts.show("Too slow for cruise control.", { to = player, key = CRUISE_VALUE })
        return
    end
    setCruise(player, ride, speed)
end)

Events.FixedUpdate:connect(function(deltaSeconds: number)
    noteRidesFromElsewhere()
    keepFlipping(deltaSeconds)
    for matchId, ride in rides do
        local player = Players.get(matchId)
        if not player or not ride.vehicle:isValid() or hasLeftSeat(player, ride) then
            endRide(matchId, ride)
            continue
        end
        keepFeetPlaced(player, ride)
        keepHandsOnWheel(player, ride)
        holdToFlip(player, ride, deltaSeconds)
        if not ride.vehicle.seats[ride.seat].drives then
            continue
        end
        local input = player.moveInput
        local change = settings.steerSpeed * deltaSeconds
        ride.steer = math.clamp(input.right, ride.steer - change, ride.steer + change)
        local throttle, brake = holdSpeed(player, ride, input)
        ride.vehicle:drive({
            throttle = throttle,
            brake = brake,
            steer = ride.steer,
            handbrake = input.jump,
            power = if input.run then settings.lowGear else 1,
        })
    end
end)

-- ============================================================
-- 5. Flipping back over
-- ============================================================
-- A vehicle that ends up on its side or roof is no use to anyone, so
-- it can be put back on its wheels: by anyone on foot, with use, or by
-- anyone inside, holding jump for a second. Only once it has nearly
-- stopped, so it can't be flipped mid-roll. While it's tipped over,
-- its use prompt says so. A game mode that wants a rollover to stay a
-- rollover turns it off with flipBack in "vehicles:setup".

local PROMPT_EVERY = 0.25 -- Seconds between looks at which vehicles are tipped over.

local function promptFor(vehicle: ServerEntity): string
    return if settings.flipBack and isTipped(vehicle) then FLIP_OVER else GET_IN
end

Timers.every(PROMPT_EVERY, function()
    for id, vehicle in vehicles do
        if not vehicle:isValid() then
            vehicles[id] = nil
            continue
        end
        local prompt = promptFor(vehicle)
        if vehicle.useText ~= prompt and (vehicle.useText == GET_IN or vehicle.useText == FLIP_OVER) then
            vehicle.useText = prompt
        end
    end
end)

-- ============================================================
-- 6. The horn
-- ============================================================
-- The driver holds the horn key (client/vehicles.luau, section 3), and
-- the server plays the horn from the vehicle while it's held, so
-- everyone near hears it and it moves with the car. A vehicle's own mod
-- can give it its own horn: a sound named horn in that mod (for
-- "dune_hopper:dune_hopper", "dune_hopper:horn"). Otherwise it's ours,
-- a stand-in two-note horn. A game mode turns horns off with horn in
-- "vehicles:setup".

local STAND_IN_HORN = "vehicles:horn"

local hornSounds: { [string]: string } = {}

-- Sounds.duration says there's no such sound with an error, so asking
-- through pcall tells us whether the vehicle's mod has a horn. Each
-- model is looked up once.
local function hornSoundOf(vehicle: ServerEntity): string
    local model = vehicle.model
    local known = hornSounds[model]
    if known then
        return known
    end
    local modId = string.match(model, "^([^:]+):")
    local own = if modId then `{modId}:horn` else nil
    local sound = if own and pcall(Sounds.duration, own) then own else STAND_IN_HORN
    hornSounds[model] = sound
    return sound
end

Net.listen(Shared.Horn, function(player, request)
    local ride = rides[player.matchId]
    if not ride or not ride.vehicle:isValid() then
        return
    end
    local drives = ride.vehicle.seats[ride.seat].drives == true
    if not request.down or not drives or not settings.horn then
        stopHorn(ride)
    elseif not ride.horn then
        ride.horn = Sounds.play(hornSoundOf(ride.vehicle), { follow = ride.vehicle, looping = true })
    end
end)
