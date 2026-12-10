--!strict

-- ============================================================
-- Traitor: moving on to the next map
-- ============================================================
-- After a number of rounds on a map (rounds_per_map, 6 to start with;
-- 0 stays on the same map), the server moves on to the next of its
-- maps when the round is over, and everyone comes along: their games
-- reconnect by themselves (Session.next).
--
-- Which maps: the server owner lists them in [mode_settings], like
-- maps = ["traitor_*", "skate_park"]. Each entry is a map id, and * stands
-- for anything, so "traitor_*" is every map whose id starts with
-- traitor_. They're matched against the maps installed for Traitor
-- that it can be played on, in the order listed (maps one entry
-- matches come in id order). The next map is the one after this map in
-- that list, round and round.
--
-- With two or more maps to go to, everyone votes (shared/map_vote.luau,
-- client/map_vote.luau): when a map's last round starts, up to four of
-- the listed maps (never this one) are sent to every player's game, so
-- their pictures are loaded in time; once that round's story has been
-- told, the vote is open for 15 seconds, the round's end waiting for
-- it. Each player has one vote and may change it; bots don't vote. The
-- most votes wins; a tie, or no votes, goes to the one listed first.
-- With one map to go to, it simply goes there.
--
-- When it's decided, everyone is told where to ("Next map: Foundry."),
-- and "traitor:next_map" { map, name } is posted on the server, for a
-- mod that shows it or keeps it.
-- ============================================================

local Shared = require("../shared/traitor")
local MapVote = require("../shared/map_vote")
local settings = require("./modules/settings").values

-- Seconds the winner shows before everyone moves on.
local WINNER_SECONDS = 2

-- A Lua pattern for a map entry: * stands for anything, the rest is
-- taken as written.
local function patternOf(entry: string): string
    local escaped = string.gsub(entry, "[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0")
    return "^" .. string.gsub(escaped, "%*", ".*") .. "$"
end

-- Entries already warned about, so a mistyped or old map id is said once.
local warned: { [string]: boolean } = {}

-- The maps the server moves through, in order, each once.
-- None when the game has no Traitor mode to switch to (Traitor loaded
-- some other way, as in a test), so it stays on this map.
local function cycle(): { MapDescriptor }
    local ok, found = pcall(Session.maps, "traitor")
    if not ok then
        return {}
    end
    local installed: { MapDescriptor } = found
    table.sort(installed, function(first: MapDescriptor, second: MapDescriptor): boolean
        return first.id < second.id
    end)
    local listed: { MapDescriptor } = {}
    local seen: { [string]: boolean } = {}
    for _, entry in settings.maps do
        local pattern = patternOf(entry)
        local matched = false
        for _, map in installed do
            local named = string.find(map.id, pattern) ~= nil
            matched = matched or named
            if named and not seen[map.id] and Session.mapFit("traitor", map.id).fit ~= "doesnt_fit" then
                seen[map.id] = true
                table.insert(listed, map)
            end
        end
        if not matched and not warned[entry] then
            warned[entry] = true
            Log.warn(`Traitor's maps list has "{entry}", which is no map installed for Traitor. Traitor's maps are named traitor_*.`)
        end
    end
    return listed
end

-- The map after this one, or nil when there's nowhere else to go.
local function nextMap(): MapDescriptor?
    local current = Session.current()
    local here = if current then current.map.id else ""
    local listed = cycle()
    for index, map in listed do
        if map.id == here then
            local after = listed[index % #listed + 1]
            return if after.id ~= here then after else nil
        end
    end
    return listed[1]
end

local roundsHere = 0
-- The maps the vote offers, from when the last round starts.
local offered: { MapDescriptor } = {}
local votes: { [string]: number } = {}
local isVoting = false
-- The round's over-seconds before the vote made it wait, to put back
-- if moving on fails.
local overBefore = 0

local function isLastRound(): boolean
    return settings.roundsPerMap > 0 and roundsHere + 1 >= settings.roundsPerMap
end

-- Up to MOST_MAPS of the listed maps other than this one, picked at
-- random when there are more, kept in the order they're listed.
local function pickOffered(): { MapDescriptor }
    local current = Session.current()
    local here = if current then current.map.id else ""
    local others: { MapDescriptor } = {}
    for _, map in cycle() do
        if map.id ~= here then
            table.insert(others, map)
        end
    end
    while #others > MapVote.MOST_MAPS do
        table.remove(others, math.random(1, #others))
    end
    return others
end

local function playersText(map: MapDescriptor): string
    local players = map.players
    return if players then `{players.min}–{players.max} players` else ""
end

local function sendMaps(to: ServerPlayer?)
    local ids, names, pictures, players = {}, {}, {}, {}
    for _, map in offered do
        table.insert(ids, map.id)
        table.insert(names, map.name)
        table.insert(pictures, map.picture or "")
        table.insert(players, playersText(map))
    end
    local data = { ids = ids, names = names, pictures = pictures, players = players }
    if to then
        Net.sendTo(MapVote.Maps, to, data)
    else
        Net.broadcast(MapVote.Maps, data)
    end
end

local function voters(): number
    local count = 0
    for _, player in Players.all() do
        count += if player.isBot then 0 else 1
    end
    return count
end

local function counts(): { number }
    local tally = table.create(#offered, 0)
    for _, choice in votes do
        tally[choice] += 1
    end
    return tally
end

local function sendTally()
    local tally = counts()
    local voted = 0
    for _ in votes do
        voted += 1
    end
    Net.broadcast(MapVote.Tally, { counts = tally, voted = voted, players = voters() })
end

-- Tells everyone and moves on, a moment later, so the card can show
-- where to.
-- Set once it's moving on, so a round ending before the switch doesn't
-- move on again; cleared if the switch fails.
local isMovingOn = false

local function moveOn(map: MapDescriptor, delay: number)
    isMovingOn = true
    Messages.post("chat:say", { text = `Next map: {map.name}.` })
    Messages.post("traitor:next_map", { map = map.id, name = map.name })
    local nextId = map.id
    Timers.after(delay, function()
        local ok, problem = pcall(Session.next, { gameMode = "traitor", map = nextId })
        if not ok then
            Log.warn(`Traitor couldn't move on to {nextId}: {problem}`)
            isMovingOn = false
            -- Players hear it, and the map plays a full set of rounds
            -- again instead of voting after every one.
            local current = Session.current()
            local here = if current then ` We'll stay on {current.map.name}.` else ""
            Messages.post("chat:say", { text = `{map.name} wouldn't load.{here}` })
            roundsHere = 0
            if overBefore > 0 then
                Messages.post("traitor:setup", { overSeconds = overBefore })
            end
        end
    end)
end

local function closeVote()
    isVoting = false
    local tally = counts()
    local best = 1
    for index, count in tally do
        if count > tally[best] then
            best = index
        end
    end
    Net.broadcast(MapVote.Won, { choice = best })
    moveOn(offered[best], WINNER_SECONDS)
end

local voteEndsAt = 0

local function openData(): { endsAt: number, rounds: number, mapName: string }
    local current = Session.current()
    return { endsAt = voteEndsAt, rounds = roundsHere, mapName = if current then current.map.name else "" }
end

local function openVote()
    isVoting = true
    table.clear(votes)
    voteEndsAt = Timers.now() + MapVote.SECONDS
    Net.broadcast(MapVote.Open, openData())
    sendTally()
    Timers.after(MapVote.SECONDS, closeVote)
end

Messages.listen("traitor:phase", function(data: any)
    if isMovingOn then
        return
    end
    if data.phase == Shared.PLAYING and isLastRound() then
        offered = pickOffered()
        if #offered >= 2 then
            sendMaps(nil)
        end
        return
    end
    if data.phase ~= Shared.OVER then
        return
    end
    roundsHere += 1
    if settings.roundsPerMap <= 0 or roundsHere < settings.roundsPerMap then
        return
    end
    -- The maps went out when this round started, unless it became the
    -- last one since (rounds_per_map lowered during it): send them now,
    -- or nobody's game would have a card to vote on.
    if #offered == 0 then
        offered = pickOffered()
        if #offered >= 2 then
            sendMaps(nil)
        end
    end
    if #offered == 0 then
        roundsHere = 0
        return
    elseif #offered == 1 then
        local only = nextMap() or offered[1]
        moveOn(only, settings.overSeconds * 0.75)
        return
    end
    overBefore = settings.overSeconds
    Messages.post("traitor:setup", { overSeconds = overBefore + MapVote.SECONDS + WINNER_SECONDS + 1 })
    Timers.after(overBefore, openVote)
end)

Net.listen(MapVote.Cast, function(player, data)
    local choice = data.choice
    local isChoice = choice == math.floor(choice) and choice >= 1 and choice <= #offered
    if not isVoting or not isChoice or player.isBot then
        return
    end
    votes[player.matchId] = choice
    sendTally()
end)

-- Someone joining gets the maps, and, while the vote is open, the vote
-- too, so they can have their say.
Events.PlayerJoined:connect(function(player)
    if #offered < 2 then
        return
    end
    sendMaps(player)
    if isVoting then
        Net.sendTo(MapVote.Open, player, openData())
        sendTally()
    end
end)

Events.PlayerLeft:connect(function(player)
    if votes[player.matchId] then
        votes[player.matchId] = nil
        sendTally()
    end
end)
