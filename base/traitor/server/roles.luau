--!strict

-- ============================================================
-- Traitor: dealing roles
-- ============================================================
-- When play starts, roles are dealt in secret among the round's
-- players: one traitor for every four players (at least one), and an
-- inspector once there are enough players. Everyone else is crew.
--
-- Each player is told only their own role; traitors are also told who
-- the other traitors are. The server posts "traitor:roles_dealt"
-- { roles = { [matchId] = role } } for the rest of the mode (and your
-- mods) on the server. When the round is over, every role is shown to
-- everyone.
-- ============================================================

local Shared = require("../shared/traitor")
local Roles = require("./modules/roles")
-- playersPerTraitor and inspectorFrom, changed with "traitor:setup".
local settings = require("./modules/settings").values

-- ============================================================
-- Dealing
-- ============================================================

local function shuffled(list: { string }): { string }
    local copy = table.clone(list)
    for index = #copy, 2, -1 do
        local other = math.random(1, index)
        copy[index], copy[other] = copy[other], copy[index]
    end
    return copy
end

-- Traitors are told which of them are still alive: when roles are
-- dealt, and again whenever one dies, so no marker hangs over a body.
-- Each traitor's game is always sent where the others are, even through
-- walls, so their markers can show; nobody else's is.
local function tellTraitors()
    local traitors: { ServerPlayer } = {}
    local matchIds: { string } = {}
    local names: { string } = {}
    for matchId, role in Roles.all() do
        local player = Players.get(matchId)
        if player and role == Roles.TRAITOR then
            table.insert(traitors, player)
            if player.isAlive then
                table.insert(matchIds, player.matchId)
                table.insert(names, player.name)
            end
        end
    end
    for _, player in Players.all() do
        player:showPositionTo(if table.find(traitors, player) then traitors else {})
    end
    for _, traitor in traitors do
        Net.sendTo(Shared.Allies, traitor, { matchIds = matchIds, names = names })
    end
end

local function tellEveryone(dealt: { [string]: string })
    for matchId, role in dealt do
        local player = Players.get(matchId)
        if player then
            player:setValue("traitor:role", role, { visibleTo = "owner" })
            player:setValue("traitor:inspector", if role == Roles.INSPECTOR then true else nil, { visibleTo = "everyone" })
        end
    end
    tellTraitors()
end

Events.PlayerDied:connect(function(player)
    if Roles.of(player.matchId) == Roles.TRAITOR then
        tellTraitors()
    end
end)

local function deal(players: { string })
    local order = shuffled(players)
    local traitorCount = math.max(1, math.floor(#order / settings.playersPerTraitor))
    local dealt: { [string]: string } = {}
    for index, matchId in order do
        if index <= traitorCount then
            dealt[matchId] = Roles.TRAITOR
        elseif index == traitorCount + 1 and #order >= settings.inspectorFrom then
            dealt[matchId] = Roles.INSPECTOR
        else
            dealt[matchId] = Roles.CREW
        end
    end
    Roles.set(dealt)
    tellEveryone(dealt)
    Messages.post("traitor:roles_dealt", { roles = dealt })
end

-- Between rounds nobody has a role, and nobody is sent anyone's place
-- through walls any more.
local function clearAll()
    Roles.clear()
    for _, player in Players.all() do
        player:setValue("traitor:role", nil)
        player:setValue("traitor:inspector", nil)
        player:showPositionTo({})
    end
end

-- Every role, for everyone, once the round is over.
type Revealed = { matchId: string, name: string }

local function reveal()
    local traitors: { Revealed } = {}
    local inspectorId, inspector = "", ""
    for matchId, role in Roles.all() do
        local player = Players.get(matchId)
        local name = if player then player.name else matchId
        if role == Roles.TRAITOR then
            table.insert(traitors, { matchId = matchId, name = name })
        elseif role == Roles.INSPECTOR then
            inspectorId, inspector = matchId, name
        end
    end
    table.sort(traitors, function(first: Revealed, second: Revealed): boolean
        return first.name < second.name
    end)
    local traitorIds, traitorNames = {}, {}
    for _, traitor in traitors do
        table.insert(traitorIds, traitor.matchId)
        table.insert(traitorNames, traitor.name)
    end
    Net.broadcast(Shared.Reveal, {
        traitorIds = traitorIds,
        traitors = traitorNames,
        inspectorId = inspectorId,
        inspector = inspector,
    })
end

Messages.listen("traitor:phase", function(data: any)
    if data.phase == Shared.PLAYING then
        deal(data.players)
    elseif data.phase == Shared.OVER then
        reveal()
    elseif data.phase == Shared.PREPARING or data.phase == Shared.WAITING or data.phase == Shared.WARM_UP then
        clearAll()
    end
end)
