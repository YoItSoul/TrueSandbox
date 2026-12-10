--!strict

-- ============================================================
-- Vehicle fuel
-- ============================================================
-- Every vehicle has a tank. While someone sits in its driver's seat
-- and its engine is on, it burns fuel: a little when it idles, more
-- the harder the driver presses on. When the tank runs dry the engine
-- stops (vehicle.engineOn = false), and the vehicle rolls to a halt.
-- A jerrycan (Base's prop, under Props) fills it up again: stand by
-- the vehicle and press use on the can.
--
-- It's off until someone turns it on, so a sandbox doesn't run out of
-- fuel by surprise. The server's host turns it on in the server
-- folder's vehicle_fuel.toml, and a game mode with:
--   Messages.post("vehicle_fuel:setup", { on = true })
--
-- Each vehicle's fuel is its "vehicle_fuel" value, from 0 (empty) to 1
-- (full), which every player's game can read, so a HUD can show it.
-- ============================================================

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================

local settings = {
    on = false, -- Whether vehicles burn fuel at all.
    tankSeconds = 600, -- How long a full tank lasts at full throttle, in seconds (10 to 36000).
    idleShare = 0.1, -- How much an idling engine burns, as a share of full throttle (0 to 1).
    canShare = 0.5, -- How much of a tank one jerrycan holds (0.05 to 1).
}

-- A game mode's setup changes them. A value that doesn't fit is left
-- as it was, and one line in the log says why.
Messages.takeSettings("vehicle_fuel:setup", settings, {
    ranges = {
        tankSeconds = { min = 10, max = 36000 },
        idleShare = { min = 0, max = 1 },
        canShare = { min = 0.05, max = 1 },
    },
})

-- The host's own file, vehicle_fuel.toml in the server folder. The
-- game writes it the first time, with every line commented out.
local TEMPLATE = [[
# Base's vehicle fuel. Take the # off a line to change it.

# Whether vehicles burn fuel. A game mode can still turn it on or off.
# on = false

# How long a full tank lasts at full throttle, in seconds.
# tankSeconds = 600

# How much an idling engine burns, as a share of full throttle.
# idleShare = 0.1

# How much of a tank one jerrycan holds.
# canShare = 0.5
]]

local loaded = Config.load(TEMPLATE)
if loaded.problem then
    Log.warn(`vehicle_fuel.toml: {loaded.problem}`)
elseif loaded.values and next(loaded.values) then
    Messages.post("vehicle_fuel:setup", loaded.values)
end

-- ============================================================
-- 2. Each vehicle's tank
-- ============================================================
-- The tank's exact level lives here. Its "vehicle_fuel" value is sent
-- only when a whole percent changes, so driving doesn't send a new
-- value to every player every step.

local FUEL = "vehicle_fuel"

local vehicles: { [number]: ServerEntity } = {}
local tanks: { [number]: number } = {}
local stalled: { [number]: boolean } = {}
-- Tanks burn each tick only while there are vehicles (section 3).
local followVehicles: () -> ()

local function publish(vehicle: ServerEntity, fuel: number)
    local rounded = math.round(fuel * 100) / 100
    if vehicle:getValue(FUEL) ~= rounded then
        vehicle:setValue(FUEL, rounded, { visibleTo = "everyone" })
    end
end

-- A vehicle starts full, unless it was saved with some fuel already.
local function fuelOf(vehicle: ServerEntity): number
    local fuel = tanks[vehicle.id]
    if fuel == nil then
        local saved = vehicle:getValue(FUEL)
        fuel = if type(saved) == "number" then math.clamp(saved, 0, 1) else 1
        tanks[vehicle.id] = fuel
    end
    return fuel
end

-- Fills or drains the tank. Running dry stops the engine, and fuel
-- starts it again, but only if it was the empty tank that stopped it:
-- a vehicle whose engine was shot off stays stopped.
local function setFuel(vehicle: ServerEntity, fuel: number)
    fuel = math.clamp(fuel, 0, 1)
    tanks[vehicle.id] = fuel
    publish(vehicle, fuel)
    if fuel <= 0 and not stalled[vehicle.id] then
        stalled[vehicle.id] = true
        vehicle.engineOn = false
    elseif fuel > 0 and stalled[vehicle.id] then
        stalled[vehicle.id] = nil
        vehicle.engineOn = true
    end
end

Events.EntitySpawned:connect(function(entity)
    if not entity:isValid() or not entity.isVehicle then
        return
    end
    vehicles[entity.id] = entity
    followVehicles()
    if settings.on then
        publish(entity, fuelOf(entity))
    end
end)

Events.EntityRemoved:connect(function(entity)
    vehicles[entity.id] = nil
    tanks[entity.id] = nil
    stalled[entity.id] = nil
end)

-- ============================================================
-- 3. Burning fuel
-- ============================================================
-- How hard the engine works: a player at the wheel by how far they
-- press forward or back, and more with run held (the vehicles mod's
-- low gear). A character driving for a mod burns half throttle while
-- it moves. Nobody at the wheel, nothing burns.

local RUN_BURN = 1.5
local MOVING = 1 -- Meters a second.

local function playerAtWheel(vehicle: ServerEntity): ServerPlayer?
    for _, player in Players.all() do
        local seat = player.seat
        local number = player.seatNumber
        if seat and number and seat.id == vehicle.id and vehicle.seats[number].drives then
            return player
        end
    end
    return nil
end

local function throttleOf(vehicle: ServerEntity): number?
    local player = playerAtWheel(vehicle)
    if player then
        local input = player.moveInput
        local push = math.min(math.abs(input.forward), 1)
        return if input.run then push * RUN_BURN else push
    end
    for _, seat in vehicle.seats do
        if seat.drives and seat.occupant then
            return if vector.magnitude(vehicle.velocity) > MOVING then 0.5 else 0
        end
    end
    return nil
end

local function burn(vehicle: ServerEntity, seconds: number)
    local throttle = throttleOf(vehicle)
    local fuel = fuelOf(vehicle)
    if throttle == nil or fuel <= 0 or not vehicle.engineOn then
        return
    end
    local share = settings.idleShare + (1 - settings.idleShare) * throttle
    setFuel(vehicle, fuel - share * seconds / settings.tankSeconds)
end

-- Turned off, every vehicle the tank stopped starts again.
local function startStalled()
    for id in stalled do
        stalled[id] = nil
        local vehicle = vehicles[id]
        if vehicle and vehicle:isValid() then
            vehicle.engineOn = true
        end
    end
end

local tickListener: Connection? = nil

local function everyTick(seconds: number)
    if next(vehicles) == nil and tickListener then
        tickListener:disconnect()
        tickListener = nil
        return
    end
    if not settings.on then
        startStalled()
        return
    end
    for _, vehicle in vehicles do
        if vehicle:isValid() then
            burn(vehicle, seconds)
        end
    end
end

function followVehicles()
    if not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

-- ============================================================
-- 4. Jerrycans
-- ============================================================
-- Base's jerrycan prop holds canShare of a tank. Press use on it
-- standing by a vehicle and it fills the nearest one within reach, as
-- far as the tank takes and the can has. An empty can is just a prop.

local CAN = "true:jerrycan"
local CAN_LEFT = "vehicle_fuel_can" -- 0 to 1 of a full can.
local REACH = 3 -- Meters from the player to the vehicle's middle.

local function tell(player: ServerPlayer, text: string)
    Messages.post("chat:tell", { matchId = player.matchId, text = text })
end

local function leftIn(can: ServerEntity): number
    local left = can:getValue(CAN_LEFT)
    return if type(left) == "number" then left else 1
end

local function markCan(can: ServerEntity)
    local hasFuel = settings.on and leftIn(can) > 0
    can.usable = hasFuel
    can.useText = if hasFuel then "Refuel" else nil
end

Events.EntitySpawned:connect(function(entity)
    if entity:isValid() and entity.model == CAN then
        markCan(entity)
    end
end)

local function nearestVehicle(player: ServerPlayer): ServerEntity?
    local nearest: ServerEntity? = nil
    local nearestDistance = REACH
    for _, vehicle in vehicles do
        local distance = vector.magnitude(vehicle:toWorld(vehicle.bounds.center) - player.position)
        if vehicle:isValid() and distance <= nearestDistance then
            nearest = vehicle
            nearestDistance = distance
        end
    end
    return nearest
end

local function pour(player: ServerPlayer, can: ServerEntity)
    local vehicle = nearestVehicle(player)
    if not vehicle then
        tell(player, "Stand by a vehicle to fill it up.")
        return
    end
    local fuel = fuelOf(vehicle)
    local poured = math.min(leftIn(can) * settings.canShare, 1 - fuel)
    if poured <= 0 then
        tell(player, "Its tank is already full.")
        return
    end
    setFuel(vehicle, fuel + poured)
    can:setValue(CAN_LEFT, leftIn(can) - poured / settings.canShare)
    markCan(can)
end

Events.PlayerUsed:connect(function(player, used)
    if settings.on and used and used.model == CAN and leftIn(used) > 0 then
        pour(player, used)
    end
end)

-- Turning fuel on or off makes cans usable or not, and shows every
-- vehicle's tank.
Messages.listen("vehicle_fuel:setup", function()
    Timers.after(0, function()
        for _, entity in Entities.all() do
            if entity.model == CAN then
                markCan(entity)
            elseif entity.isVehicle and settings.on then
                publish(entity, fuelOf(entity))
            end
        end
    end)
end)

return {}
