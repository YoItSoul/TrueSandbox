--!strict

-- ============================================================
-- Traitor: the round
-- ============================================================
-- Rounds go: getting ready (everyone back, damage off, pick up a
-- weapon), playing (roles dealt, the dead stay dead), and over (who
-- won). With too few players for a round, everyone warms up until
-- enough join: a free for all with the round's weapons and ammo, back
-- a few seconds after dying. The moment there are enough, everyone is
-- brought back and a round starts. Base's own coming back after death
-- is off: the round decides who comes back, and when.
--
-- Other parts of the mode and other mods follow the round through
-- messages on the server:
--   "traitor:phase" { phase, seconds, players }  the round moved on;
--                                     players lists the round's user ids
--   "traitor:end_round" { why }       ends the round now (the win
--                                     checks post it; so can your mod)
-- ============================================================

local Shared = require("../shared/traitor")
local Settings = require("./modules/settings")
local Topics = require("./modules/topics")

-- ============================================================
-- 1. Numbers you can change
-- ============================================================

-- Servers and other mods change these with "traitor:setup", like
-- Messages.post("traitor:setup", { playingSeconds = 600 }): how many
-- players a round needs, how long each part lasts, and whether to warm
-- up while there are too few (modules/settings.luau has them all).
local settings = Settings.values
-- Everyone starts a round with only these, when their mods are
-- installed. Guns and ammo have to be found (see weapons.luau).
local STARTING_WEAPONS = { "odd_crowbar", "carry" }
-- Someone this close to a spot is standing on it.
local SPOT_TAKEN_METERS = 1

-- Gives the phase under way its new length (section 3).
local changeLength: (key: string) -> ()
local hasteChanged: () -> ()

Settings.watch(function(names)
    for _, name in names do
        changeLength(name)
    end
    if table.find(names, "haste") then
        -- Haste turned off mid-round gives the round its whole length;
        -- turned on, it only counts from the next round.
        hasteChanged()
    end
    if table.find(names, "warmUp") then
        -- Applied right away when nothing is under way (see section 3).
        Messages.post("traitor:settle", nil)
    end
end)

-- ============================================================
-- 2. Where people come back
-- ============================================================

local points: { Topics.SpawnPoint } = {}
-- Where each player sent out of sight (section 4) was before, so on a
-- map without spots they come back there, not 2 km under the map.
local parkedFrom: { [string]: vector } = {}

Messages.listen(Topics.MapSpawns, function(data: Topics.MapSpawns)
    points = data.points
end)

-- Base's respawning is off: the round brings people back.
Messages.post("base:respawn", { automatic = false })

local function spotFor(index: number): (vector?, vector?)
    if #points == 0 then
        return nil, nil
    end
    local point = points[(index - 1) % #points + 1]
    return vector.create(point.x, point.y, point.z), vector.create(0, point.facing or 0, 0)
end

local function isTakenFor(player: ServerPlayer, point: Topics.SpawnPoint): boolean
    for _, other in Players.inRadius(vector.create(point.x, point.y, point.z), SPOT_TAKEN_METERS) do
        if other ~= player then
            return true
        end
    end
    return false
end

-- A spot nobody else is standing on, picked at random, so two people
-- never come back inside each other; any spot when every one is taken.
local function freeSpotFor(player: ServerPlayer): number
    local free: { number } = {}
    for index, point in points do
        if not isTakenFor(player, point) then
            table.insert(free, index)
        end
    end
    return if #free > 0 then free[math.random(1, #free)] else math.random(1, math.max(1, #points))
end

local function shuffled<T>(list: { T }): { T }
    local copy = table.clone(list)
    for index = #copy, 2, -1 do
        local other = math.random(1, index)
        copy[index], copy[other] = copy[other], copy[index]
    end
    return copy
end

-- Back on their feet at a spot of their own, with full health and only
-- the starting weapons.
local function bringBack(player: ServerPlayer, index: number)
    local position, rotation = spotFor(index)
    position = position or parkedFrom[player.matchId]
    parkedFrom[player.matchId] = nil
    if not player.isAlive then
        player:respawn(if position then { position = position, rotation = rotation } else nil)
    elseif position then
        player:teleport(position)
    end
    player.health = player.maxHealth
    for _, weapon in player.inventory do
        player:removeWeapon(weapon)
    end
    for _, name in STARTING_WEAPONS do
        local weapon = Weapons.get(name)
        if weapon then
            player:giveWeapon(weapon)
        end
    end
end

-- ============================================================
-- 3. Phases
-- ============================================================

local phase = Shared.WAITING
local startedAt = 0
local endsAt = 0
local note = ""
local roundNumber = 0
-- The user ids playing this round. Whoever joins later waits for the
-- next one.
local inRound: { [string]: boolean } = {}

local function tell(player: ServerPlayer?)
    local data = { phase = phase, endsAt = endsAt, note = note, round = roundNumber }
    if player then
        Net.sendTo(Shared.Round, player, data)
    else
        Net.broadcast(Shared.Round, data)
        -- For the rest of the server (bots), which also needs to know
        -- when the end moves.
        Messages.post("traitor:round_ends", { endsAt = endsAt })
    end
end

local function enter(next: string, seconds: number, why: string?)
    phase = next
    -- Deaths, and where people are, are only secret in a real round.
    local isRealRound = next ~= Shared.WARM_UP
    Players.setSecrets({ deaths = isRealRound, positions = isRealRound })
    startedAt = Timers.now()
    endsAt = if seconds > 0 then startedAt + seconds else 0
    note = why or ""
    tell(nil)
    local players = {}
    for matchId in inRound do
        table.insert(players, matchId)
    end
    Messages.post("traitor:phase", { phase = phase, seconds = seconds, players = players })
    -- Who's playing a round, for any mod that cares, like the admin
    -- mod keeping staff in the round from using powers on it.
    local isRound = phase == Shared.PREPARING or phase == Shared.PLAYING
    Messages.post("round:playing", { players = if isRound then players else {} })
end

-- A new length counts at once for the phase under way, so a setup
-- that arrives just after a round got going still counts.
local LENGTH_OF = {
    [Shared.PREPARING] = "preparingSeconds",
    [Shared.PLAYING] = "playingSeconds",
    [Shared.OVER] = "overSeconds",
}

local function lengthOf(key: string): number
    if key == "preparingSeconds" then
        return settings.preparingSeconds
    end
    return if key == "playingSeconds" then settings.playingSeconds else settings.overSeconds
end

changeLength = function(key: string)
    if LENGTH_OF[phase] ~= key or endsAt == 0 then
        return
    end
    local seconds = lengthOf(key)
    local isHasty = key == "playingSeconds" and settings.haste
    endsAt = if seconds <= 0 then 0 elseif isHasty then math.min(endsAt, startedAt + seconds) else startedAt + seconds
    tell(nil)
end

-- How long a round lasts at first: with haste, a short start that
-- deaths add to (section 4); without, the whole round.
local function playingStart(): number
    return if settings.haste then math.min(settings.hasteStartSeconds, settings.playingSeconds) else settings.playingSeconds
end

hasteChanged = function()
    if phase == Shared.PLAYING and endsAt > 0 and not settings.haste then
        endsAt = startedAt + settings.playingSeconds
        tell(nil)
    end
end

local function startPreparing()
    roundNumber += 1
    inRound = {}
    for index, player in shuffled(Players.all()) do
        inRound[player.matchId] = true
        bringBack(player, index)
    end
    Messages.post("doors:reset", nil)
    enter(Shared.PREPARING, settings.preparingSeconds)
end

local function isEnoughForRound(): boolean
    return Players.count() >= settings.leastPlayers
end

local function startWarmUp(why: string)
    inRound = {}
    for index, player in shuffled(Players.all()) do
        inRound[player.matchId] = true
        bringBack(player, index)
    end
    Messages.post("doors:reset", nil)
    enter(Shared.WARM_UP, 0, why)
end

-- The round's card says how many more players it waits for. The count
-- can pass the number a round needs for a moment, as people join just
-- as the round starts, so it never says "0 more".
local function waitForPlayers()
    local missing = math.max(1, settings.leastPlayers - Players.count())
    local players = if missing == 1 then "player" else "players"
    local why = `{missing} more {players} to start`
    local wanted = if settings.warmUp then Shared.WARM_UP else Shared.WAITING
    if phase == wanted then
        note = why
        tell(nil)
    elseif wanted == Shared.WARM_UP then
        startWarmUp(why)
    else
        enter(Shared.WAITING, 0, why)
    end
end

Messages.listen(Topics.EndRound, function(data: Topics.EndRound)
    if phase ~= Shared.PLAYING then
        return
    end
    enter(Shared.OVER, settings.overSeconds, data.why or "The round is over")
end)

-- Between rounds: start one when there are enough players, or switch
-- between waiting and warming up when the setting changed.
local function settle()
    if phase ~= Shared.WAITING and phase ~= Shared.WARM_UP then
        return
    end
    if isEnoughForRound() then
        startPreparing()
    else
        waitForPlayers()
    end
end

Messages.listen("traitor:settle", settle)

-- Checked on the physics step against the game's clock, like the rest
-- of the game's rules, so the frame rate never changes when a phase ends.
Events.FixedUpdate:connect(function()
    if phase == Shared.WAITING or phase == Shared.WARM_UP then
        if isEnoughForRound() then
            startPreparing()
        end
        return
    end
    if endsAt == 0 or Timers.now() < endsAt then
        return
    end
    if phase == Shared.PREPARING then
        if not isEnoughForRound() then
            waitForPlayers()
        else
            enter(Shared.PLAYING, playingStart())
        end
    elseif phase == Shared.PLAYING then
        Messages.post("traitor:time_up", nil)
    elseif phase == Shared.OVER then
        if isEnoughForRound() then
            startPreparing()
        else
            waitForPlayers()
        end
    end
end)

-- With nobody's win checks loaded, time running out still ends it.
Messages.listen("traitor:time_up", function()
    if phase == Shared.PLAYING and endsAt > 0 and Timers.now() >= endsAt then
        Timers.after(0.2, function()
            if phase == Shared.PLAYING then
                enter(Shared.OVER, settings.overSeconds, "Time ran out")
            end
        end)
    end
end)

-- ============================================================
-- 4. Joining, and damage outside the round
-- ============================================================

-- Someone joining while a round gets ready plays it, from a spot of
-- their own with the starting weapons, like everyone already there.
-- Someone joining mid-round watches until the next one. They're moved
-- far out of sight first, so they leave no body anyone could mistake
-- for one of the round's. The next round brings them back at a spot,
-- or where they were if the map has none.
local OUT_OF_SIGHT = vector.create(0, -2000, 0)

-- Nothing out there holds them up, and the game doesn't stop a dead
-- player from falling, so anyone parked who has fallen far is put
-- back, at rest. Otherwise they fall for the whole round, hundreds of
-- kilometers down. The check runs only while someone is parked.
local PARKED_FALL_METERS = 100
local holding: Connection? = nil

local function holdParked()
    if next(parkedFrom) == nil and holding then
        holding:disconnect()
        holding = nil
        return
    end
    for matchId in parkedFrom do
        local player = Players.get(matchId)
        local hasFallen = player ~= nil and player.position.y < OUT_OF_SIGHT.y - PARKED_FALL_METERS
        if player and hasFallen and not player.isAlive then
            player:teleport(OUT_OF_SIGHT, { velocity = vector.zero })
        end
    end
end

Events.PlayerSpawned:connect(function(player)
    if (phase == Shared.PLAYING or phase == Shared.OVER) and not inRound[player.matchId] then
        parkedFrom[player.matchId] = parkedFrom[player.matchId] or player.position
        player:teleport(OUT_OF_SIGHT)
        player:kill()
        holding = holding or Timers.every(1, holdParked)
    end
end)

Events.PlayerJoined:connect(function(player)
    tell(player)
    if phase == Shared.WARM_UP or phase == Shared.PREPARING then
        inRound[player.matchId] = true
        bringBack(player, freeSpotFor(player))
    end
    if phase == Shared.WAITING or phase == Shared.WARM_UP then
        waitForPlayers()
    end
end)

Events.PlayerLeft:connect(function(player)
    inRound[player.matchId] = nil
    parkedFrom[player.matchId] = nil
    if phase == Shared.WAITING or phase == Shared.WARM_UP then
        -- Counted after they're gone.
        Timers.after(0, waitForPlayers)
    end
end)

-- Players who joined while the map was still loading started wherever
-- the game put them. Once the map says where its spots are, the
-- warm-up puts everyone on one.
Messages.listen("map:spawns", function()
    if phase == Shared.WARM_UP then
        for index, player in shuffled(Players.all()) do
            bringBack(player, index)
        end
    end
end)

-- Haste: each death in a round adds time, never past the round's
-- whole length.
Events.PlayerDied:connect(function(player)
    if phase ~= Shared.PLAYING or not settings.haste or not inRound[player.matchId] or endsAt == 0 then
        return
    end
    endsAt = math.min(endsAt + settings.hasteSecondsPerDeath, startedAt + settings.playingSeconds)
    tell(nil)
end)

-- While warming up, the dead are back at a random spot after a moment.
Events.PlayerDied:connect(function(player)
    if phase ~= Shared.WARM_UP then
        return
    end
    local matchId = player.matchId
    Timers.after(settings.warmUpRespawnSeconds, function()
        local dead = Players.get(matchId)
        if phase == Shared.WARM_UP and dead and not dead.isAlive then
            bringBack(dead, freeSpotFor(dead))
        end
    end)
end)

-- Nobody gets hurt while getting ready, while waiting, or once the
-- round is over.
Events.PlayerHit:connect(function(hit)
    if phase ~= Shared.PLAYING and phase ~= Shared.WARM_UP then
        hit.damage = 0
    end
end)

waitForPlayers()
