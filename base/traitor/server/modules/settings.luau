--!strict

-- ============================================================
-- Traitor: numbers you can change
-- ============================================================
-- Servers and other mods change these without touching the mode:
--
--   Messages.post("traitor:setup", { playingSeconds = 600, warmUp = false })
--
-- Bots that fill the empty places can also be picked when the game
-- starts, from the main menu's Who can play (Session.bots()). That's
-- where fillWithBots, fillTo, and botSkill start, and a setup still
-- changes them.
--
-- The host picks a few more when the game starts: the round's length,
-- how many are traitors, how many a round needs, how long to get
-- ready, and whether to warm up. They're the [[setting]]s in mod.toml,
-- read here with Session.modeSettings(), and a setup still changes
-- them too.
--
-- Any left out stay as they were. A value that doesn't fit (a name
-- that isn't here, the wrong kind, or out of range) is left as it was,
-- and one line in the log names it. The rest of the mode reads them
-- from here, and parts that must act on a change watch for it.

local values = {
    -- The round: how many players it needs, and how long each part is.
    leastPlayers = 3,
    preparingSeconds = 25,
    playingSeconds = 8 * 60,
    overSeconds = 12,
    -- Seconds before someone killed while warming up is back.
    warmUpRespawnSeconds = 3,
    -- Whether to warm up while there are too few players, or just wait.
    warmUp = true,
    -- Whether to fill the game with bots, for trying the mode alone or
    -- filling a quiet server (bots.luau), how many players they fill it
    -- up to (never fewer than leastPlayers; 8 makes two traitors and an
    -- inspector), and how well they play: "easy", "normal", or "hard".
    fillWithBots = false,
    fillTo = 8,
    botSkill = "normal",
    -- One traitor for this many players, and an inspector once a round
    -- has this many.
    playersPerTraitor = 4,
    inspectorFrom = 5,
    -- Guns lying around for each player, and the fewest; ammo boxes for
    -- each gun, when the map has no ammo spots.
    pickupsPerPlayer = 4,
    leastPickups = 16,
    ammoPerGun = 0.5,
    -- Standing: what hurting your own side costs, what a round gives
    -- back, and how hard you hit with less of it.
    penaltyPerDamage = 0.25,
    killPenalty = 15,
    roundRecovery = 5,
    fullDamageFrom = 90,
    leastDamageShare = 0.5,
    -- A player whose standing is below this when a round ends is kicked,
    -- for a server that wants it (0, the start, never kicks anyone).
    kickBelow = 0,
    -- How many rounds are played on a map before the server moves on
    -- (0 stays on the same map), and which maps it moves through: map
    -- ids, where * stands for anything, like "traitor_*" (map_cycle.luau).
    roundsPerMap = 6,
    maps = { "traitor_*" },
    -- Haste: a round starts this long (never longer than playingSeconds)
    -- and each death adds this much, up to playingSeconds, so a quiet
    -- round ends sooner and a busy one runs on. Off, a round always
    -- lasts playingSeconds.
    haste = true,
    hasteStartSeconds = 5 * 60,
    hasteSecondsPerDeath = 30,
}

export type Values = typeof(values)

local chosenBots = Session.bots()
if chosenBots then
    values.fillWithBots = true
    values.botSkill = chosenBots.skill
    values.fillTo = chosenBots.players or values.fillTo
end

-- Players for each traitor, for each of the "traitors" choices.
local PLAYERS_PER_TRAITOR = table.freeze({
    ["one in five"] = 5,
    ["one in four"] = 4,
    ["one in three"] = 3,
} :: { [string]: number })

local picked = Session.modeSettings()
local roundMinutes, traitors = picked.round_minutes, picked.traitors
local leastPlayers, gettingReady = picked.least_players, picked.getting_ready_seconds
values.playingSeconds = if type(roundMinutes) == "number" then roundMinutes * 60 else values.playingSeconds
values.playersPerTraitor = if type(traitors) == "string" then PLAYERS_PER_TRAITOR[traitors] or 4 else 4
values.leastPlayers = if type(leastPlayers) == "number" then leastPlayers else values.leastPlayers
values.preparingSeconds = if type(gettingReady) == "number" then gettingReady else values.preparingSeconds
values.warmUp = picked.warm_up ~= false
local kickBelow = picked.kick_below_standing
values.kickBelow = if type(kickBelow) == "number" then kickBelow else values.kickBelow
local roundsPerMap, maps = picked.rounds_per_map, picked.maps
values.roundsPerMap = if type(roundsPerMap) == "number" then roundsPerMap else values.roundsPerMap
values.maps = if type(maps) == "table" and #maps > 0 then table.clone(maps :: any) else values.maps
values.haste = picked.haste ~= false

local ZERO_OR_MORE = table.freeze({ min = 0 } :: SettingRange)
local ONE_OR_MORE = table.freeze({ min = 1 } :: SettingRange)

local RANGES = table.freeze({
    leastPlayers = ZERO_OR_MORE,
    fillTo = ZERO_OR_MORE,
    preparingSeconds = ZERO_OR_MORE,
    playingSeconds = ZERO_OR_MORE,
    overSeconds = ZERO_OR_MORE,
    warmUpRespawnSeconds = ZERO_OR_MORE,
    playersPerTraitor = ONE_OR_MORE,
    inspectorFrom = ONE_OR_MORE,
    pickupsPerPlayer = ZERO_OR_MORE,
    leastPickups = ZERO_OR_MORE,
    ammoPerGun = ZERO_OR_MORE,
    penaltyPerDamage = ZERO_OR_MORE,
    killPenalty = ZERO_OR_MORE,
    roundRecovery = ZERO_OR_MORE,
    fullDamageFrom = ZERO_OR_MORE,
    leastDamageShare = table.freeze({ min = 0, max = 1 } :: SettingRange),
    kickBelow = table.freeze({ min = 0, max = 100 } :: SettingRange),
    roundsPerMap = ZERO_OR_MORE,
    hasteStartSeconds = ONE_OR_MORE,
    hasteSecondsPerDeath = ZERO_OR_MORE,
} :: { [string]: SettingRange })

local watchers: { (names: { string }) -> () } = {}

Messages.takeSettings("traitor:setup", values, {
    ranges = RANGES,
    changed = function(names)
        for _, watcher in watchers do
            watcher(names)
        end
    end,
})

local Settings = {}

Settings.values = values

-- Calls watcher with the names of the settings each "traitor:setup"
-- changed, after they've changed.
function Settings.watch(watcher: (names: { string }) -> ())
    table.insert(watchers, watcher)
end

return Settings
