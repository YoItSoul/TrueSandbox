--!strict

-- ============================================================
-- Admin: watching players
-- ============================================================
--   spectate <player>   watch them (through their eyes, or from
--                       behind them: the admin picks on their screen)
--   spectate            fly around as a free camera
--   unspectate          back where you were
--
-- The engine does the hiding (player:spectate). While an admin
-- spectates, nobody else's game is told where they are, nothing
-- hits or hurts them, and their keys only move their camera. Their
-- own game is sent what the watched player's game would be sent
-- about other people, so watching never shows more than that
-- player could see.
--
-- Players are never told who is watching whom. That's on purpose:
-- cheaters behave while they know they're watched, and in other
-- games cheats read "who's watching me" lists for exactly that.
-- What keeps it fair instead:
--   * you can only watch people your rank outranks, like every
--     other power, so a moderator can't spy on an admin;
--   * every start, switch, and stop goes in the admin log with how
--     long it lasted, and the other admins on are told;
--   * while watching, an admin's voice reaches only other admins, so
--     they can't pass on what they see or give themselves away;
--   * unspectate puts them back exactly where they were.
-- Players can always see who the admins are (the scoreboard and
-- /admins): only what an admin is doing at the moment is private.
-- Once they stop, the public admin log says whom they watched and
-- for how long, so it's private only while it lasts.
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local Ranks = require("./ranks")
local Shared = require("../../shared/spectating")
local Telling = require("./telling")
local Told = require("../../shared/told")

local CHECK_SECONDS = 2
-- Tells the admin's own game (and only theirs) to show the
-- spectating card. A game mode spectating someone shows its own.
local CARD_VALUE = "admin:spectating"
local OWN_GAME_ONLY: ValueOptions = { visibleTo = "owner" }

-- When each admin started, for the log ("for 3 minutes"), and whom
-- they watched, for the public log once they stop.
local startedAt: { [string]: number } = {}
local watchedNames: { [string]: { string } } = {}

local function lasted(player: ServerPlayer): string
    local seconds = os.time() - (startedAt[player.matchId] or os.time())
    if seconds < 60 then
        return `{seconds} seconds`
    end
    return `{seconds // 60} minutes`
end

-- "watched Bea and Cy unseen for 3 minutes", once it's over.
local function publishWatch(player: ServerPlayer)
    local names = watchedNames[player.matchId] or {}
    watchedNames[player.matchId] = nil
    local whom = if #names > 0 then `watched {table.concat(names, ", ")} unseen` else "flew as a free camera"
    AdminLog.publish(player, `{whom} for {lasted(player)}`)
end

-- Everyone this admin may watch, by name: not themselves, nobody
-- else spectating, and only people they outrank.
local function watchable(actor: ServerPlayer): { ServerPlayer }
    local list: { ServerPlayer } = {}
    for _, player in Players.all() do
        if player ~= actor and not player.isSpectating and Ranks.outranks(actor, player) then
            table.insert(list, player)
        end
    end
    table.sort(list, function(first: ServerPlayer, second: ServerPlayer)
        return first.name < second.name
    end)
    return list
end

local function begin(actor: ServerPlayer, target: ServerPlayer?)
    if not actor.isSpectating then
        startedAt[actor.matchId] = os.time()
        actor:setValue(CARD_VALUE, true, OWN_GAME_ONLY)
    end
    actor:spectate(target)
end

-- ============================================================
-- 1. Starting, switching, stopping
-- ============================================================

local function watch(actor: ServerPlayer?, target: ServerPlayer): Telling.Said
    if not actor then
        return Told.make("spectate puts your camera on them, so it only works in the game.")
    end
    local problem = Actions.gate(actor, "spectate", target)
        or (if target == actor then Told.make("You can't watch yourself.") else nil)
        or (if target.isSpectating then Told.make("{name} is spectating too.", { name = target.name }) else nil)
    if problem then
        return problem
    end
    begin(actor, target)
    local names = watchedNames[actor.matchId] or {}
    watchedNames[actor.matchId] = names
    if not table.find(names, target.name) then
        table.insert(names, target.name)
    end
    AdminLog.record(`{AdminLog.who(actor)} started watching {AdminLog.who(target)}`)
    local watching = Told.make("{by} is watching {name}.", { by = actor.name, name = target.name })
    Telling.tellOtherStaff(watching, { actor, target })
    return Told.make("Watching {name}. Only admins hear you while you watch.", { name = target.name })
end

local function fly(actor: ServerPlayer?): Telling.Said
    if not actor then
        return Told.make("spectate moves your camera, so it only works in the game.")
    end
    local problem = Actions.gate(actor, "spectate", nil)
    if problem then
        return problem
    end
    begin(actor, nil)
    AdminLog.record(`{AdminLog.who(actor)} is flying as a free camera`)
    return Told.make("Free camera: move where you look. Only admins hear you while you watch.")
end

local function stop(actor: ServerPlayer?): Telling.Said
    if not actor or not actor.isSpectating then
        return Told.make("You aren't spectating.")
    end
    local howLong = lasted(actor)
    publishWatch(actor)
    actor:stopSpectating()
    actor:removeValue(CARD_VALUE)
    startedAt[actor.matchId] = nil
    AdminLog.record(`{AdminLog.who(actor)} stopped spectating after {howLong}`)
    return Told.make("Back where you were.")
end

-- The next or previous player after the one being watched, so the
-- admin's game never has to know who else is spectating.
local function step(actor: ServerPlayer, direction: number): Telling.Said
    local list = watchable(actor)
    if #list == 0 then
        return Told.make("There's nobody you can watch.")
    end
    local current = 0
    for index, player in list do
        if player == actor.watching then
            current = index
        end
    end
    local nextIndex = if current == 0 and direction < 0 then #list else (current + direction - 1) % #list + 1
    return watch(actor, list[nextIndex])
end

-- ============================================================
-- 2. Keeping it fair while it lasts
-- ============================================================

-- A rank taken away mid-watch, or a watched player who's since
-- been given a higher rank, ends it. Checked every two seconds,
-- which also catches admin.toml being reloaded.
local function recheck()
    for _, player in Players.all() do
        if not startedAt[player.matchId] then
            continue
        end
        local watched = player.watching
        if not Ranks.has(player, "spectate") or Actions.gate(player, "spectate", nil) then
            Telling.tell(player, stop(player))
        elseif watched and not Ranks.outranks(player, watched) then
            begin(player, nil)
            local key = "{name}'s rank is now as high as yours, so you're a free camera."
            Telling.tell(player, Told.make(key, { name = watched.name }))
        end
    end
end

-- Only other admins hear an admin who's watching. The engine
-- already keeps spectators from being heard nearby; this also
-- covers game modes that let everyone talk by radio.
local function hearOnlyStaff(hearing: VoiceHearing)
    if startedAt[hearing.speaker.matchId] and hearing.speaker.isSpectating then
        hearing.how = if Telling.isStaff(hearing.listener) then "radio" else "none"
    end
end

-- The keys on the spectating card ask for these.
local function answer(actor: ServerPlayer, action: string, matchId: string): Telling.Said
    if action == "stop" then
        return stop(actor)
    elseif action == "free" then
        return fly(actor)
    elseif action == "next" or action == "previous" then
        return step(actor, if action == "next" then 1 else -1)
    end
    local target = Players.get(matchId)
    return if target then watch(actor, target) else Told.make("They've left.")
end

local function listen()
    Timers.every(CHECK_SECONDS, recheck)
    Events.VoiceHearing:connect(hearOnlyStaff)
    Net.listen(Shared.Request, function(actor, asked)
        Telling.tell(actor, answer(actor, asked.action, asked.matchId))
    end)
end

local function forget(player: ServerPlayer)
    if startedAt[player.matchId] then
        AdminLog.record(`{AdminLog.who(player)} left while spectating, after {lasted(player)}`)
        publishWatch(player)
        startedAt[player.matchId] = nil
    end
end

return table.freeze({
    watch = watch,
    fly = fly,
    stop = stop,
    step = step,
    listen = listen,
    forget = forget,
})
