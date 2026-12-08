--!strict

-- ============================================================
-- Vehicle locks
-- ============================================================
-- Lock and Unlock are lines in the interaction menu (G) and the context
-- menu (C), on a vehicle. A locked vehicle keeps everyone out but:
--   - on a vehicle someone owns: its owner, whoever they share their
--     things with, and the host, the same people entity:allows lets
--     change it (Base's prop protection and the sharing mod);
--   - on a vehicle nobody owns: whoever locked it.
-- Only they see Lock and Unlock, too. Whoever is already inside stays,
-- and can still change seats; a lock only keeps others from getting
-- in. The vehicles mod asks every mod before anyone takes a seat
-- (vehicles:taking_seat), and this mod says no to the rest, so they
-- see "It's locked." as a toast.
--
-- Each vehicle's "vehicle_locks_locked" value is true while it's
-- locked, for everyone to see, so a HUD or use prompt can show it.
-- ============================================================

local LOCKED_VALUE = "vehicle_locks_locked"
local REACH = 6 -- How near you need to be to lock one, in meters.
local LOCKED_TEXT = "It's locked."

-- Who locked each vehicle, by its id, for vehicles nobody owns.
local lockedBy: { [number]: string } = {}

local function isLocked(vehicle: ServerEntity): boolean
    return vehicle:getValue(LOCKED_VALUE) == true
end

-- Whether the lock lets this player in, or lets them unlock it.
local function hasKey(player: ServerPlayer, vehicle: ServerEntity): boolean
    if vehicle.owner then
        return vehicle:allows(player)
    end
    local by = lockedBy[vehicle.id]
    return by == nil or by == player.matchId
end

local CLICK = "vehicle_locks:lock_chirp"

local function setLocked(player: ServerPlayer, vehicle: ServerEntity, locked: boolean)
    vehicle:setValue(LOCKED_VALUE, if locked then true else nil, { visibleTo = "everyone" })
    lockedBy[vehicle.id] = if locked then player.matchId else nil
    Sounds.play(CLICK, { position = vehicle.position, pitch = if locked then 1 else 0.85, caption = "A car's lock chirps" })
    Toasts.show(if locked then "Locked." else "Unlocked.", { to = player, key = "vehicle_locks" })
end

Interactions.add("lock", {
    text = "Lock",
    group = "Vehicle",
    order = 10,
    range = REACH,
    canRun = function(_player: ServerPlayer, target: ServerEntity)
        return target.isVehicle and not isLocked(target)
    end,
    run = function(player: ServerPlayer, target: ServerEntity)
        setLocked(player, target, true)
    end,
})

Interactions.add("unlock", {
    text = "Unlock",
    group = "Vehicle",
    order = 11,
    range = REACH,
    canRun = function(player: ServerPlayer, target: ServerEntity)
        return target.isVehicle and isLocked(target) and hasKey(player, target)
    end,
    run = function(player: ServerPlayer, target: ServerEntity)
        setLocked(player, target, false)
    end,
})

-- Getting in: a locked vehicle lets in only who has the key. Changing
-- seats inside (from is given) is never stopped.
Messages.listen("vehicles:taking_seat", function(data: JsonValue?, _from: string)
    if type(data) ~= "table" then
        return
    end
    local question = data :: { [string]: JsonValue }
    local vehicle = if type(question.vehicle) == "number" then Entities.get(question.vehicle) else nil
    if question.from ~= nil or not vehicle or not isLocked(vehicle) then
        return
    end
    local player = if type(question.player) == "string" then Players.get(question.player) else nil
    if not player or not hasKey(player, vehicle) then
        question.allowed = false
        question.reason = LOCKED_TEXT
    end
end)

Events.EntityRemoved:connect(function(entity)
    lockedBy[entity.id] = nil
end)

return {}
