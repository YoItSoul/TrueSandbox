--!strict

local Shared = require("../shared/doors")
local Fragments = require("./modules/door_fragments")
local DoorLocks = require("./modules/door_locks")
local Repairs = require("./modules/door_repairs")
local DoorList = require("./modules/door_list")
local sounds = require("./modules/door_sounds")
require("./modules/door_rebuilds")

-- ============================================================
-- 1. Numbers you can change
-- ============================================================
-- A game mode changes how far and how fast doors swing, whether they
-- break, and how long a broken map door stays broken, without touching
-- this file:
--
--   Messages.post("doors:setup", { openAngle = 70, swingSpeed = 60 })
--   Messages.post("doors:setup", { breakable = false })
--
-- Any you leave out stay as they were. A value that doesn't fit (the
-- wrong kind, or out of range) is left as it was, and one line in the
-- log names it, so whoever made the game mode can see why nothing
-- changed. The rest are how a door is built to behave.

local REACH = Use.range -- How close you have to be to use a door, in meters.
local BURST_SPEED = 900 -- Degrees per second when its lock is shot out and it bursts open.
local TOPPLE_SPEED = 1.2 -- How hard a door blown off its hinges is tipped over, in meters a second.

local settings = {
    openAngle = 95, -- How far a door swings open, in degrees (10 to 180).
    swingSpeed = 160, -- Degrees per second when you open it by hand (10 to 1000).
    breakable = true, -- false keeps every door whole.
    -- How long a map's broken door waits before it's rebuilt, in seconds.
    repairSeconds = Repairs.seconds,
}

Messages.takeSettings("doors:setup", settings, {
    ranges = {
        openAngle = { min = 10, max = 180 },
        swingSpeed = { min = 10, max = 1000 },
        repairSeconds = { min = 0 },
    },
    changed = function(names)
        if table.find(names, "breakable") then
            DoorList.setBreakable(settings.breakable)
        end
        Repairs.seconds = settings.repairSeconds
    end,
})

-- ============================================================
-- 2. Remembering doors
-- ============================================================
-- A door turns around its hinge: the edge on its left. We remember
-- where it stood closed and where its hinge is, then while it swings,
-- every physics step we turn it a little toward where it should be.
--
-- Other mods talk to doors through values on the door:
--   door:setValue("locked", true)       locks it (only the server knows)
--   door:setValue("unbreakable", true)  keeps it whole
-- and through messages: "doors:opened" and "doors:closed" each
-- carry { door = door id, player = user id }.

type Door = DoorList.Door
local doors = DoorList.doors
local fragmentDoor = DoorList.fragmentDoor
-- Swings a door whose lock was shot out (below, once swing is).
local openWhereHit: (door: Door, from: vector) -> ()
-- Swings a door on the physics step until it gets there (section 3).
-- Doors set up before that section runs are looked at there instead.
local startSwinging: ((door: Door) -> ())? = nil

-- A new door from the spawn menu stands on the floor. A map's doors
-- stand where the map put them, and a door set up before (back from a
-- save) where it was.
local function setUp(entity: ServerEntity)
    -- Another mod can destroy something the moment it spawns, so it may
    -- be gone by the time this runs.
    if not entity:isValid() or doors[entity.id] then
        return
    end
    local isNew = not DoorList.wasSetUp(entity)
    if isNew and entity.model == Shared.MODEL and not entity:hasTag("map") then
        DoorList.standOnFloor(entity)
    end
    DoorList.remember(entity, settings.swingSpeed)
    -- A door back from a save in the middle of a swing finishes it.
    local door = doors[entity.id]
    if door and door.angle ~= door.target and startSwinging then
        startSwinging(door)
    end
end

-- The game's door is a kind of entity (Entities.define), named like
-- its model, "doors:door", so maps and other mods spawn it the same
-- way. The game hands us each one: a new one, one back from a save, or
-- every one in the world when this mod reloads.
Entities.define("door", {
    model = Shared.MODEL,
    tags = { "door" },
    frozen = true,
    usable = true,
    useText = "Open",
    onSpawned = setUp,
})
require("../shared/spawnlist")

-- Any other model tagged "door" is a door too, without the kind.
Events.EntitySpawned:connect(function(entity)
    if entity.kind == nil and DoorList.isDoor(entity) then
        setUp(entity)
    end
end)

for _, entity in Entities.withTag("door") do
    if entity.kind == nil then
        setUp(entity)
    end
end

-- Off its hinges, a door stood on its edge would just stand there: a
-- nudge at the top tips it over.
local function tipOver(door: Door, fell: { number })
    local facing = door.entity:toWorldDirection(vector.create(0, 0, 1))
    local side = if math.random() < 0.5 then -1 else 1
    for _, id in fell do
        local fragment = Entities.get(id)
        if fragment and fragment.position.y > door.entity.position.y + 0.3 then
            fragment:push(facing * (side * fragment.mass * TOPPLE_SPEED))
        end
    end
end

-- A fragment broke: whatever it cut off from the hinges falls, and if
-- nothing hangs any more the door is down. Either way a map's door is
-- noted for rebuilding.
local function loseFragment(door: Door, lost: Entity)
    local number = Fragments.numberOf(door.fragments, lost.id)
    if not number then
        return
    end
    local doorId = door.entity.id
    local fell, isHanging, lostLock = Fragments.lose(door.fragments, number)
    for _, id in fell do
        fragmentDoor[id] = nil
    end
    Repairs.broken(doorId)
    if not isHanging then
        tipOver(door, fell)
        Messages.post("doors:broken", { door = doorId })
    elseif lostLock then
        door.entity:setValue("locked", nil)
        Messages.post("doors:lock_broken", { door = doorId })
        DoorLocks.lost(lost.id, lost.position, function(from)
            openWhereHit(door, from)
        end)
    end
end

-- A door removed some other way drops all its fragments. When a door
-- and its fragments go in the same moment, the door's own removal
-- drops them, so a fragment of a door that's gone already is skipped.
Events.EntityRemoved:connect(function(entity)
    local door = doors[entity.id]
    if door then
        DoorList.drop(door)
        Repairs.broken(entity.id)
        return
    end
    local owner = doors[fragmentDoor[entity.id] or 0]
    fragmentDoor[entity.id] = nil
    if owner and owner.entity:isValid() then
        loseFragment(owner, entity)
    end
end)

-- ============================================================
-- 3. Swinging
-- ============================================================

-- Doors swing on the physics step, so a door opens just as fast
-- whatever the frame rate. Only the doors on the move are looked at,
-- and with none moving we stop listening to FixedUpdate altogether: a
-- map full of doors standing still costs the server's tick nothing.
local swinging: { [number]: Door } = {}
local swingListener: Connection? = nil

local function swingStep(deltaSeconds: number)
    for id, door in swinging do
        -- A removed door is let go of in EntityRemoved, with its fragments.
        if doors[id] ~= door or not door.entity:isValid() then
            swinging[id] = nil
        elseif door.angle ~= door.target then
            local step = door.speed * deltaSeconds
            door.angle += math.clamp(door.target - door.angle, -step, step)
            DoorList.place(door)
            if door.angle == door.target and door.target ~= 0 then
                Fragments.setOpen(door.entity, door.fragments, true)
            end
            -- The latch clicks shut the moment the door gets there.
            if door.angle == 0 then
                Sounds.play(sounds.close, { position = door.entity.position })
            end
        end
        if door.angle == door.target then
            swinging[id] = nil
        end
    end
    if next(swinging) == nil and swingListener then
        swingListener:disconnect()
        swingListener = nil
    end
end

local function swingUntilThere(door: Door)
    swinging[door.entity.id] = door
    if not swingListener then
        swingListener = Events.FixedUpdate:connect(swingStep)
    end
end
startSwinging = swingUntilThere

for _, door in doors do
    if door.angle ~= door.target then
        swingUntilThere(door)
    end
end

-- The door opens away from whoever pushes it.
local function awayFrom(door: Door, position: vector): number
    local facing = door.entity:toWorldDirection(vector.create(0, 0, 1))
    local side = vector.dot(position - door.entity.position, facing)
    return if side >= 0 then settings.openAngle else -settings.openAngle
end

-- ============================================================
-- 4. Using and picking
-- ============================================================

-- You use the door you look at. An open door has swung out of the
-- way, so looking at its empty doorway counts too.
local DOORWAY_CONE = math.cos(math.rad(35))

local function doorwayInSight(player: ServerPlayer): Door?
    local nearest: Door? = nil
    local nearestDistance = REACH
    for _, door in doors do
        local doorway = door.hinge + door.offset
        local toward = vector.create(doorway.x, player.eyePosition.y, doorway.z) - player.eyePosition
        local distance = vector.magnitude(toward)
        local isAhead = distance > 0 and vector.dot(toward / distance, player.lookDirection) >= DOORWAY_CONE
        if door.target ~= 0 and isAhead and distance < nearestDistance then
            nearest, nearestDistance = door, distance
        end
    end
    return nearest
end

-- A door destroyed a moment ago stays on the list until the game says
-- it's gone (EntityRemoved, above), so the door found is checked.
local function liveDoor(door: Door?): Door?
    return if door and door.entity:isValid() then door else nil
end

local function doorInSight(player: ServerPlayer): Door?
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = REACH, ignore = { player } })
    local id = if hit and hit.entity then hit.entity.id else nil
    local door = if id then doors[id] or doors[fragmentDoor[id] or 0] else nil
    return liveDoor(door or doorwayInSight(player))
end

-- `who` is the user id of the player behind it, or "" for a
-- character opening it on its own. `sound` plays as it starts to swing;
-- a closing door sounds when it shuts (section 3).
local function swing(door: Door, target: number, speed: number, sound: string?, who: string)
    Fragments.setOpen(door.entity, door.fragments, false)
    door.target = target
    door.speed = speed
    door.entity.useText = if target == 0 then "Open" else "Close"
    Fragments.setUseText(door.fragments, door.entity.useText or "Open")
    if sound then
        Sounds.play(sound, { position = door.entity.position })
    end
    local topic = if target == 0 then "doors:closed" else "doors:opened"
    Messages.post(topic, { door = door.entity.id, player = who })
    swingUntilThere(door)
end

openWhereHit = function(door, from)
    if door.entity:isValid() and door.target == 0 then
        swing(door, awayFrom(door, from), BURST_SPEED, sounds.burst, "")
    end
end

-- Other mods' characters open doors too: post "doors:open" with the
-- door's id, where the opener stands, and the matchId of the player
-- they open it for (optional), { door, x, y, z, player }. Its shape
-- checks what arrives, and hands us the door and the player themselves.
-- Locked doors stay shut.
type DoorsOpen = { door: ServerEntity?, x: number, y: number, z: number, player: ServerPlayer? }

local DoorsOpen: MessageDescriptor<DoorsOpen> = Messages.define("doors:open", {
    door = "entity",
    x = "number",
    y = "number",
    z = "number",
    player = "player?",
})

Messages.listen(DoorsOpen, function(data: DoorsOpen)
    local door = if data.door then liveDoor(doors[data.door.id]) else nil
    if not door or door.target ~= 0 or door.entity:getValue("locked") == true then
        return
    end
    local who = if data.player then data.player.matchId else ""
    swing(door, awayFrom(door, vector.create(data.x, data.y, data.z)), settings.swingSpeed, sounds.open, who)
end)

-- Keep holding use on a locked door and you pick the lock: slow and
-- quiet, where shooting the lock out is fast and loud. Look away or
-- let go and you start over. A picked door posts "doors:picked"
-- { door, player }.
--
-- How long you've held goes by the game's clock, Timers.now(), not the
-- computer's (os.clock), so a lock takes the same game time to pick at
-- any frame rate, and on a server that's falling behind.

type Pick = { door: number, since: number }

local picking: { [string]: Pick } = {}
-- Listening to FixedUpdate only while someone picks, like the swing.
local pickListener: Connection? = nil

-- The picker hears how it ended, so their card says so.
local function endPick(player: ServerPlayer, isPicked: boolean)
    picking[player.matchId] = nil
    Net.sendTo(Shared.PickEnded, player, { picked = isPicked })
end

local function keepPicking(matchId: string, pick: Pick)
    local player = Players.get(matchId)
    if not player then
        picking[matchId] = nil
        return
    end
    local door = if player.isAlive and player.isUsing and not player.isSpectating then doorInSight(player) else nil
    if not door or door.entity.id ~= pick.door then
        endPick(player, false)
    elseif Timers.now() - pick.since >= Shared.PICK_SECONDS then
        endPick(player, true)
        door.entity:setValue("locked", nil)
        Messages.post("doors:picked", { door = door.entity.id, player = matchId })
    end
end

local function pickStep()
    for matchId, pick in picking do
        keepPicking(matchId, pick)
    end
    if next(picking) == nil and pickListener then
        pickListener:disconnect()
        pickListener = nil
    end
end

local function startPicking(matchId: string, pick: Pick)
    picking[matchId] = pick
    if not pickListener then
        pickListener = Events.FixedUpdate:connect(pickStep)
    end
end

-- Pressing use on a door, or looking through an open door's
-- doorway, opens or closes it. Use on anything else isn't ours.
Events.PlayerUsed:connect(function(player, used)
    if not player.isAlive or (used and not doors[used.id] and not fragmentDoor[used.id]) then
        return
    end
    local door = doorInSight(player)
    if not door then
        return
    end
    if door.entity:getValue("locked") == true then
        Sounds.play(sounds.locked, { position = door.entity.position })
        local since = Timers.now()
        Net.sendTo(Shared.Locked, player, { endsAt = since + Shared.PICK_SECONDS })
        startPicking(player.matchId, { door = door.entity.id, since = since })
        return
    end
    local isOpen = door.target ~= 0
    swing(door, if isOpen then 0 else awayFrom(door, player.position), settings.swingSpeed, if isOpen then nil else sounds.open, player.matchId)
end)

Events.PlayerLeft:connect(function(player)
    picking[player.matchId] = nil
end)

-- ============================================================
-- 5. Characters open doors
-- ============================================================
-- Routes go through doors (they don't block navigation), so a
-- character a mod sends somewhere with character:moveTo opens a
-- closed door it walks up to, away from itself, the way a player's
-- use does. A door it may not open, a locked one, or any door for a
-- character whose body has the tag "doors:stays_out" (a monster that
-- should be kept out), stops it on its own side, and "doors:blocked"
-- { door, character } (both entity ids) says so, for your script to
-- decide: pick the lock, shoot it out, or go round. Simple characters
-- pass through anything solid, so without that they'd walk on.
--
-- Checked ten times a second, only for characters that are walking,
-- and far enough ahead that a running one never gets past a door
-- between checks.

local CHARACTER_CHECK_SECONDS = 0.1
local CHARACTER_REACH = 1 -- How close a standing character's feet are to a door it reaches, in meters.
local STAYS_OUT = "doors:stays_out"

-- How far ahead to look: the reach, plus two checks of running.
local function reachOf(character: Character): number
    return CHARACTER_REACH + character.runSpeed * CHARACTER_CHECK_SECONDS * 2
end

-- A closed door near the character and in front of it.
local function doorInFront(character: Character): Door?
    for _, entity in Entities.inRadius(character.position, reachOf(character)) do
        local door = liveDoor(doors[entity.id] or doors[fragmentDoor[entity.id] or 0])
        local toward = if door then door.hinge + door.offset - character.position else vector.zero
        if door and door.target == 0 and vector.dot(toward, character.lookDirection) > 0 then
            return door
        end
    end
    return nil
end

local function mayOpen(character: Character, door: Door): boolean
    return door.entity:getValue("locked") ~= true and not character.entity:hasTag(STAYS_OUT)
end

local function reach(character: Character, door: Door)
    if mayOpen(character, door) then
        swing(door, awayFrom(door, character.position), settings.swingSpeed, sounds.open, "")
        return
    end
    character:stopMoving()
    Messages.post("doors:blocked", { door = door.entity.id, character = character.entity.id })
end

Timers.every(CHARACTER_CHECK_SECONDS, function()
    for _, character in Characters.all() do
        local door = if character.isAlive and character.isMoving then doorInFront(character) else nil
        if door then
            reach(character, door)
        end
    end
end)
