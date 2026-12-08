--!strict

-- ============================================================
-- Vehicles: getting in, changing seats, getting out, and driving
-- ============================================================
-- A vehicle is any model with kind = "vehicle" in its models.toml. Its
-- seats are listed there too (vehicle.seats), each with where it is and
-- whether it's the driver's. A person sits with player:sit(vehicle,
-- seatNumber), and every physics step the server turns the driver's
-- movement keys (player.moveInput) into vehicle:drive({ throttle, steer,
-- handbrake }). The driver's hands are on the wheel, so their weapons are
-- put away; passengers keep theirs. Someone another mod seats with
-- player:sit drives and gets out the same way (section 2). A vehicle on
-- its side or roof can be flipped back over (section 5), and the driver
-- has a horn (section 6) and cruise control (section 4).
--
-- Other server mods change how it works with messages, so nobody needs
-- a vehicles mod of their own:
--   post "vehicles:setup"        { seatSwitching, steerSpeed, stepOut,
--                                lowGear, armedDrivers, flipBack,
--                                horn, readout, cruise }: section 1
--   listen "vehicles:taking_seat"  { player, vehicle, seat, from?,
--                                driver, allowed } before anyone gets
--                                in or changes seats, asked with
--                                Messages.ask: set allowed = false and
--                                a reason the player is told. Section 3.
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
    stepOut = 1.6, -- How far out from your seat's side you land getting out, in meters (0 to 5).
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

local function isTaken(vehicle: Entity, seat: number): boolean
    for _, ride in rides do
        if ride.vehicle.id == vehicle.id and ride.seat == seat then
            return true
        end
    end
    return false
end

-- The free seats, nearest to where you stand first: walk up on the
-- passenger side and you get in on the passenger side, like a real car.
local function freeSeatsNearestFirst(vehicle: ServerEntity, from: vector): { number }
    local free: { number } = {}
    local distances: { [number]: number } = {}
    for number, seat in vehicle.seats do
        if not isTaken(vehicle, number) then
            table.insert(free, number)
            distances[number] = vector.magnitude(vehicle:toWorld(seat.position) - from)
        end
    end
    table.sort(free, function(a, b)
        return distances[a] < distances[b]
    end)
    return free
end

-- Another mod may have sat someone in that seat itself, and sit says
-- no then, so we only note a ride that really started. Someone moving
-- to another seat keeps where their hands and feet were, so the next
-- step can take them off the wheel and the pedals.
local function seatIn(player: ServerPlayer, vehicle: ServerEntity, seat: number)
    if player:sit(vehicle, seat) then
        local was = rides[player.matchId]
        rides[player.matchId] = {
            vehicle = vehicle,
            seat = seat,
            steer = 0,
            feetOn = if was then was.feetOn else nil,
            handsOnWheel = if was then was.handsOnWheel else nil,
        }
    end
end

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

-- Every vehicle can be used: use one you look at to get in, in the
-- nearest free seat you're allowed. Another mod may have destroyed
-- one the moment it spawned.
local GET_IN = "Get in"
local FLIP_OVER = "Flip over"

local vehicles: { [number]: ServerEntity } = {}

Events.EntitySpawned:connect(function(entity)
    if entity:isValid() and entity.isVehicle then
        entity.usable = true
        entity.useText = GET_IN
        vehicles[entity.id] = entity
    end
end)

-- Every mod gets a say before anyone takes a seat, getting in or
-- changing seats. Messages.ask hands each one the same table, in turn:
--   { player, vehicle, seat, from, driver, allowed = true }
-- player is their match id, vehicle the vehicle's id, seat the seat
-- they'd take, from the seat they're in now (left out when they're
-- getting in), and driver whether that seat drives. A mod that sets
-- allowed = false keeps them out of it, and its reason is what they're
-- told (ours below, if it gave none). That's how a game mode keeps
-- passengers from taking the wheel, or lets only one team drive,
-- without a vehicles mod of its own. A listener that errors says no
-- too, so a broken rule never lets everyone through.

local CANT_GET_IN = "You can't get in: a mod on this server stopped it."
local CANT_MOVE = "You can't move to that seat: a mod on this server stopped it."
local LONGEST_REASON = 120 -- Letters. The reason is one line in a toast.
local MOST_BYTES = 200 -- The longest line a toast takes.

type Answer = { [string]: JsonValue }

local function askToTake(
    player: ServerPlayer,
    vehicle: ServerEntity,
    seat: number,
    from: number?
): (boolean, Answer?)
    local question: Answer = {
        player = player.matchId,
        vehicle = vehicle.id,
        seat = seat,
        driver = vehicle.seats[seat].drives == true,
        allowed = true,
    }
    if from then
        question.from = from
    end
    local answer = Messages.ask("vehicles:taking_seat", question)
    return answer ~= nil and answer.allowed == true, answer
end

-- One line, cut to fit a toast: at most LONGEST_REASON letters and
-- MOST_BYTES bytes. Cutting where a letter starts never cuts an
-- accented letter in half.
local function oneLine(text: string): string
    local flat = string.gsub(string.gsub(text, "%c", " "), "%s+", " ")
    local trimmed = string.match(flat, "^%s*(.-)%s*$") or ""
    local past = utf8.offset(trimmed, LONGEST_REASON + 1)
    local cut = if past then string.sub(trimmed, 1, past - 1) else trimmed
    if #cut <= MOST_BYTES then
        return cut
    end
    local starts = utf8.offset(cut, 0, MOST_BYTES + 1) or (MOST_BYTES + 1)
    return string.sub(cut, 1, starts - 1)
end

-- The player sees the reason as a toast, the one way Base tells a
-- player something short. A newer reason takes the old one's place.
local REFUSED_KEY = "vehicles_refused"

local function tellPlayer(player: ServerPlayer, text: string)
    Toasts.show(text, { to = player, key = REFUSED_KEY })
end

local function tellWhy(player: ServerPlayer, answer: Answer?, otherwise: string)
    local reason = if answer then answer.reason else nil
    local said = if type(reason) == "string" then oneLine(reason) else ""
    tellPlayer(player, if said ~= "" then said else otherwise)
end

-- A listener may remove the vehicle, or seat or kill the player, while
-- we ask, so this is checked again after every answer.
local function couldStillGetIn(player: ServerPlayer, vehicle: ServerEntity): boolean
    return vehicle:isValid() and player.isAlive and rides[player.matchId] == nil
end

-- Getting in asks about each free seat, nearest first, and takes the
-- first one allowed: with the driver's seat kept for someone else, you
-- get in beside it. Only when every seat says no are you told why, with
-- the nearest one's reason.
local function getIn(player: ServerPlayer, vehicle: ServerEntity)
    local nearestNo: Answer? = nil
    local wasRefused = false
    for _, seat in freeSeatsNearestFirst(vehicle, player.position) do
        if not couldStillGetIn(player, vehicle) then
            return
        end
        if isTaken(vehicle, seat) then
            continue
        end
        local allowed, answer = askToTake(player, vehicle, seat, nil)
        if allowed then
            if couldStillGetIn(player, vehicle) and not isTaken(vehicle, seat) then
                seatIn(player, vehicle, seat)
            end
            return
        end
        if not wasRefused then
            nearestNo, wasRefused = answer, true
        end
    end
    if wasRefused and couldStillGetIn(player, vehicle) then
        tellWhy(player, nearestNo, CANT_GET_IN)
    end
end

-- Changing seats. Crouch and a seat's number only ask
-- (client/vehicles.luau), and the server decides. With seatSwitching
-- off, nothing happens, and nobody is asked. A seat that's taken or
-- doesn't exist does nothing either: you can see why.
Net.listen(Shared.ChangeSeat, function(player, request)
    local ride = rides[player.matchId]
    local seat = math.floor(request.seat)
    if not settings.seatSwitching or not ride or seat == ride.seat then
        return
    end
    local vehicle = ride.vehicle
    if not vehicle:isValid() or vehicle.seats[seat] == nil or isTaken(vehicle, seat) then
        return
    end
    local allowed, answer = askToTake(player, vehicle, seat, ride.seat)
    if not allowed then
        tellWhy(player, answer, CANT_MOVE)
        return
    end
    -- A listener could have stood them up, taken the seat, or removed
    -- the vehicle while we asked, so look again before moving them.
    if rides[player.matchId] ~= ride or not vehicle:isValid() or isTaken(vehicle, seat) then
        return
    end
    if vehicle.seats[ride.seat].drives then
        vehicle:drive({ brake = 1 })
    end
    stopHorn(ride)
    seatIn(player, vehicle, seat)
end)

-- ------------------------------------------------------------
-- Getting out where there's room
-- ------------------------------------------------------------
-- You get out at the first of these spots with room for you: the
-- seat's own exits (exits in models.toml), then beside your seat on
-- its side of the vehicle, then the other side, then on the roof. A
-- spot has room when a standing person could move there from the seat
-- without running into the map or anything but the vehicle, and fits
-- there without touching anything, the vehicle too. With no room
-- anywhere, use leaves you seated and says why; dying still gets you
-- out. Getting out of a moving vehicle, you go on at its speed.

local PERSON: PhysicsShape = { capsule = 0.35, height = 1.8 } -- The same as the engine's standing person.
local ABOVE_FEET = 0.95 -- From a spot on the floor up to where a person's middle goes.
local NO_ROOM = "There's no room to get out here."

-- It's asked while you're still seated, when your own body touches
-- nothing, so it can't get in its own way.
local function hasRoom(vehicle: ServerEntity, from: vector, middle: vector): boolean
    if Physics.cast(PERSON, from, middle, { ignore = { vehicle } }) then
        return false
    end
    return #Physics.overlap(PERSON, middle) == 0
end

-- Each spot is where a person's middle goes, in the vehicle's own space.
local function exitSpotsOf(vehicle: ServerEntity, seat: { read position: vector, read exits: { vector } }): { vector }
    local spots = {}
    for _, exit in seat.exits do
        table.insert(spots, exit + vector.create(0, ABOVE_FEET, 0))
    end
    local side = if seat.position.x >= 0 then 1 else -1
    local at = seat.position
    table.insert(spots, vector.create(at.x + side * settings.stepOut, at.y, at.z))
    table.insert(spots, vector.create(-at.x - side * settings.stepOut, at.y, at.z))
    local box = vehicle.bounds
    local roof = box.center.y + box.size.y / 2
    table.insert(spots, vector.create(at.x, roof + ABOVE_FEET, at.z))
    return spots
end

-- You climb out from your seat at the spot's height, so a wall or a
-- ceiling between you and the spot keeps you from it.
local function roomToGetOut(ride: Ride): vector?
    local vehicle = ride.vehicle
    if not vehicle:isValid() then
        return nil
    end
    local seat = vehicle.seats[ride.seat]
    for _, spot in exitSpotsOf(vehicle, seat) do
        local from = vehicle:toWorld(vector.create(seat.position.x, spot.y, seat.position.z))
        local middle = vehicle:toWorld(spot)
        if hasRoom(vehicle, from, middle) then
            return middle
        end
    end
    return nil
end

local function getOut(player: ServerPlayer, spot: vector?)
    local ride = rides[player.matchId]
    rides[player.matchId] = nil
    player:stand()
    if ride then
        placeFeet(player, ride, nil)
        handsOnWheel(player, ride, false)
        stopHorn(ride)
    end
    if not ride or not ride.vehicle:isValid() then
        return
    end
    if ride.vehicle.seats[ride.seat].drives then
        ride.vehicle:drive({ brake = 1 })
    end
    if spot then
        player:teleport(spot, { velocity = ride.vehicle.velocity })
    end
end

-- Use gets you out only where there's room.
local function tryToGetOut(player: ServerPlayer)
    local ride = rides[player.matchId]
    local spot = if ride then roomToGetOut(ride) else nil
    if ride and ride.vehicle:isValid() and not spot then
        tellPlayer(player, NO_ROOM)
        return
    end
    getOut(player, spot)
end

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

-- Use while seated gets you out, wherever you look. Otherwise use on
-- a vehicle gets you in, or flips it back over if it's on its side or
-- roof.
Events.PlayerUsed:connect(function(player, used)
    if rides[player.matchId] then
        tryToGetOut(player)
    elseif used and used.isVehicle and settings.flipBack and isTipped(used) then
        flipBack(used)
    elseif used and used.isVehicle then
        getIn(player, used)
    end
end)

Events.PlayerDied:connect(function(player)
    local ride = rides[player.matchId]
    if ride then
        getOut(player, roomToGetOut(ride))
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
