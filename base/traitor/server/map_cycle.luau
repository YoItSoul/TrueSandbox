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
-- maps = ["traitor_*", "foundry"]. Each entry is a map id, and * stands
-- for anything, so "traitor_*" is every map whose id starts with
-- traitor_. They're matched against the maps installed for Traitor
-- that it can be played on, in the order listed (maps one entry
-- matches come in id order). The next map is the one after this map in
-- that list, round and round.
--
-- When the round that moves on is over, everyone is told where to
-- ("Next map: Foundry."), and "traitor:next_map" { map, name } is
-- posted on the server, for a mod that shows it or keeps it.
-- ============================================================

local Shared = require("../shared/traitor")
local settings = require("./modules/settings").values

-- A moment before the round's last seconds run out, so nobody starts
-- getting ready on a map that's about to change.
local MOVE_ON_SHARE = 0.75

-- A Lua pattern for a map entry: * stands for anything, the rest is
-- taken as written.
local function patternOf(entry: string): string
    local escaped = string.gsub(entry, "[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0")
    return "^" .. string.gsub(escaped, "%*", ".*") .. "$"
end

-- The maps the server moves through, in order, each once.
local function cycle(): { MapDescriptor }
    local installed = Session.maps("traitor")
    table.sort(installed, function(first: MapDescriptor, second: MapDescriptor): boolean
        return first.id < second.id
    end)
    local listed: { MapDescriptor } = {}
    local seen: { [string]: boolean } = {}
    for _, entry in settings.maps do
        local pattern = patternOf(entry)
        for _, map in installed do
            local fits = Session.mapFit("traitor", map.id).fit ~= "doesnt_fit"
            if not seen[map.id] and fits and string.find(map.id, pattern) then
                seen[map.id] = true
                table.insert(listed, map)
            end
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

Messages.listen("traitor:phase", function(data: any)
    if data.phase ~= Shared.OVER then
        return
    end
    roundsHere += 1
    if settings.roundsPerMap <= 0 or roundsHere < settings.roundsPerMap then
        return
    end
    local map = nextMap()
    if not map then
        return
    end
    Messages.post("chat:say", { text = `Next map: {map.name}.` })
    Messages.post("traitor:next_map", { map = map.id, name = map.name })
    local nextId = map.id
    Timers.after(settings.overSeconds * MOVE_ON_SHARE, function()
        local ok, problem = pcall(Session.next, { gameMode = "traitor", map = nextId })
        if not ok then
            Log.warn(`Traitor couldn't move on to {nextId}: {problem}`)
        end
    end)
end)

