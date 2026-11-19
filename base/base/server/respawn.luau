--!strict

-- ============================================================
-- Coming back after you die
-- ============================================================
-- A few seconds after a player dies, they come back at one of the
-- map's spawn points, picked at random from those nobody is standing
-- on. Maps say where those are
-- by posting "map:spawns" { points = { { x, y, z, facing, team? } } }.
-- A player on a team (the "team" value) comes back at their team's
-- spots; everyone else at spots without a team first. A map without
-- any puts you back where the game first placed you. Players who join
-- start at a spot the same way.
--
-- A game mode built on Base that handles coming back itself (rounds
-- where the fallen wait, say) turns this off with
-- Messages.post("base:respawn", { automatic = false }).
-- ============================================================

local Shared = require("../shared/base")

local RESPAWN_SECONDS = Shared.RESPAWN_SECONDS
-- Someone this close to a spot is standing on it.
local SPOT_TAKEN_METERS = 1

type SpawnPoint = { x: number, y: number, z: number, facing: number?, team: string? }
type MapSpawns = { points: { SpawnPoint } }

-- A map's spots that don't fit this are left out, and one line in the
-- log names the map's mod.
local MapSpawns: MessageDescriptor<MapSpawns> = Messages.define("map:spawns", {
    points = { { x = "number", y = "number", z = "number", facing = "number?", team = "string?" } },
})

local points: { SpawnPoint } = {}
local respawning = { automatic = true }
-- Players who joined before the map said where its spots are (the
-- host's own player can, while the game is still loading).
local waitingForSpots: { [string]: boolean } = {}

Messages.takeSettings("base:respawn", respawning)

local function isTakenFor(player: ServerPlayer, point: SpawnPoint): boolean
    for _, other in Players.inRadius(vector.create(point.x, point.y, point.z), SPOT_TAKEN_METERS) do
        if other ~= player then
            return true
        end
    end
    return false
end

-- One nobody else stands on, so two people never come back inside each
-- other; any of them when every one is taken.
local function openSpotFor(player: ServerPlayer, pool: { SpawnPoint }): SpawnPoint?
    local open: { SpawnPoint } = {}
    for _, point in pool do
        if not isTakenFor(player, point) then
            table.insert(open, point)
        end
    end
    local choices = if #open > 0 then open else pool
    return if #choices > 0 then choices[math.random(1, #choices)] else nil
end

-- The player's team's spots if they're on one and the map has any,
-- then spots for everyone, then any spot at all.
local function pickSpot(player: ServerPlayer): SpawnPoint?
    local team = player:getValue("team")
    local own: { SpawnPoint } = {}
    local free: { SpawnPoint } = {}
    for _, point in points do
        if team ~= nil and point.team == team then
            table.insert(own, point)
        elseif point.team == nil then
            table.insert(free, point)
        end
    end
    return openSpotFor(player, if #own > 0 then own elseif #free > 0 then free else points)
end

local function bringBack(player: ServerPlayer)
    local spot = pickSpot(player)
    if spot then
        player:respawn({
            position = vector.create(spot.x, spot.y, spot.z),
            rotation = vector.create(0, spot.facing or 0, 0),
        })
    else
        player:respawn()
    end
end

Events.PlayerDied:connect(function(player)
    if not respawning.automatic then
        return
    end
    Timers.after(RESPAWN_SECONDS, function()
        if player:isValid() and not player.isAlive and respawning.automatic then
            bringBack(player)
        end
    end)
end)

-- The game first puts a joining player at the map's origin, which may
-- not be anywhere you can stand.
Events.PlayerJoined:connect(function(player)
    if not respawning.automatic then
        return
    end
    if #points > 0 then
        bringBack(player)
    else
        waitingForSpots[player.matchId] = true
    end
end)

Events.PlayerLeft:connect(function(player)
    waitingForSpots[player.matchId] = nil
end)

Messages.listen(MapSpawns, function(data: MapSpawns)
    points = data.points
    for matchId in waitingForSpots do
        local player = Players.get(matchId)
        if player and respawning.automatic and #points > 0 then
            bringBack(player)
        end
    end
    waitingForSpots = {}
end)
