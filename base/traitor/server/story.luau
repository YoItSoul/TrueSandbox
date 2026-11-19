--!strict

-- ============================================================
-- Traitor: the round's story
-- ============================================================
-- A round is over in minutes, and the best part of a game night is
-- telling each other what just happened. So when a round ends,
-- everyone sees its story: who won and why, who the traitors were,
-- and the moments that made it, in the order they happened:
--
--   0:42  First blood: Bea shot Alex.
--   2:05  Dee shot Bea, a traitor, just in time to save Fay.
--   3:12  Eli blew up Cy, a traitor. That ended the round.
--         Fay made it with 4 health.
--
-- Nothing here is sent while the round is on. The server writes the
-- moments down as they happen, and sends the story only once the
-- round is over, when every role is shown anyway. A cheat reading
-- what its game is sent learns nothing early.
--
-- Names travel apart from the words ({1} is the first name), so each
-- player's game shows them its own way, like "Player 3" in streamer
-- mode (client/story.luau).
--
-- Other mods add moments and read the story through messages on the
-- server:
--   "traitor:story_line" { text, players? }  adds a moment to the
--       round under way, like { text = "{1} fell off the crane",
--       players = { matchId } }: {1} is the first player listed.
--   "traitor:story" { winner, why, seconds, lines, notes }  is posted
--       when the round is over, with the names written in and each
--       line starting with its time.
-- ============================================================

local Shared = require("../shared/traitor")
local Roles = require("./modules/roles")
local Topics = require("./modules/topics")

-- ============================================================
-- 1. Numbers you can change
-- ============================================================

-- The most moments told. When more happened, the ones that matter
-- most are kept (see WEIGHTS).
local MOST_MOMENTS = 6
-- The most lines after the moments: a close call, the most kills, a
-- body nobody found.
local MOST_NOTES = 2
-- Kills by one player this close together are told as one.
local MULTI_KILL_SECONDS = 1.5
-- A traitor killed this soon after hurting someone "saved" them.
local SAVE_SECONDS = 5
-- Surviving with this much health or less is a close call.
local CLOSE_CALL_HEALTH = 20
-- A body lying unfound this long by the end is worth a line.
local UNFOUND_SECONDS = 30
-- A kill this close to the win is the one that ended the round.
local ENDING_SECONDS = 1
-- What another mod may add to one round.
local MOST_MOD_LINES = 20
local LONGEST_MOD_LINE = 160
local MOST_MOD_PLAYERS = 4

-- How much each kind of moment matters when there are more than
-- MOST_MOMENTS. Moments that weigh the same keep the earlier one.
local WEIGHTS = table.freeze({
    ending = 6,
    firstBlood = 5,
    save = 5,
    traitorDown = 4,
    ownSide = 3,
    modLine = 3,
    traitorLeft = 3,
    kill = 2,
    found = 1,
    left = 1,
    died = 1,
})

-- ============================================================
-- 2. Words
-- ============================================================
-- {1}, {2}, ... stand for the people a moment names, in order.

local VERBS: { [string]: string } = {
    bullet = "shot",
    projectile = "shot",
    explosion = "blew up",
    melee = "struck down",
    prop = "crushed",
    crush = "crushed",
    fire = "burned",
    poison = "poisoned",
}

-- Deaths with nobody else to blame.
local DEATHS: { [string]: string } = {
    fall = "{1} fell to their death",
    drown = "{1} drowned",
    fire = "{1} burned",
    explosion = "{1} was caught in a blast",
}

-- The same, said to whoever it happened to.
local VERBS_TO_YOU: { [string]: string } = {
    bullet = "shot you",
    projectile = "shot you",
    explosion = "blew you up",
    melee = "struck you down",
    prop = "crushed you",
    crush = "crushed you",
    fire = "burned you",
    poison = "poisoned you",
}

local DEATHS_TO_YOU: { [string]: string } = {
    fall = "You fell to your death",
    drown = "You drowned",
    fire = "You burned",
    explosion = "You were caught in a blast",
}

local KILLER_ROLES: { [string]: string } = {
    traitor = ", a traitor,",
    inspector = ", the inspector,",
}

local CLOSE_CALL_WORDS = "{1} made it with %d health."
local MOST_KILLS_WORDS = "{1} had the most kills: %d."

-- "Alex", "Alex and Bea", "Alex, Bea and Cy".
local function listed(words: { string }): string
    if #words <= 1 then
        return words[1] or ""
    end
    return `{table.concat(words, ", ", 1, #words - 1)} and {words[#words]}`
end

local function placeholder(index: number): string
    return "{" .. tostring(index) .. "}"
end

-- What a kill says about who died, from both sides' roles.
local function aboutVictim(killerRole: string, victimRole: string): string
    local isSameSide = Roles.sideOf(killerRole) == Roles.sideOf(victimRole)
    if victimRole == Roles.TRAITOR then
        return if isSameSide then ", a fellow traitor" else ", a traitor"
    elseif victimRole == Roles.INSPECTOR then
        return if isSameSide then ", the inspector, on their own side" else ", the inspector"
    end
    return if isSameSide then ", on their own side" else ""
end

-- ============================================================
-- 3. Writing moments down
-- ============================================================

type Person = { matchId: string, name: string }

type Kill = {
    killer: Person,
    victims: { Person },
    verb: string,
    -- " in the head", or "".
    how: string,
    about: string,
    saved: Person?,
    isFirst: boolean,
}

type Moment = {
    at: number,
    order: number,
    weight: number,
    words: string,
    people: { Person },
    kill: Kill?,
    isEnding: boolean?,
}

type Body = { person: Person, diedAt: number, isFound: boolean }

-- How one player's round ended, for the line only they see.
type Death = { at: number, kind: string, killer: Person?, killerRole: string, isOwnBlast: boolean }

local isPlaying = false
local startedAt = 0
local moments: { Moment } = {}
local winner, why = "", ""
local killsBy: { [string]: { person: Person, count: number } } = {}
-- When each traitor last hurt each player on the other side.
local hurtBy: { [string]: { [string]: { person: Person, at: number } } } = {}
local bodies: { [string]: Body } = {}
local deaths: { [string]: Death } = {}
local modLines = 0
local hasFirstBlood = false
local isTimeUp = false

local function personOf(player: ServerPlayer): Person
    return { matchId = player.matchId, name = player.name }
end

local function secondsIn(): number
    return Timers.now() - startedAt
end

local function note(words: string, people: { Person }, weight: number): Moment
    local moment: Moment = {
        at = secondsIn(),
        order = #moments + 1,
        weight = weight,
        words = words,
        people = people,
    }
    table.insert(moments, moment)
    return moment
end

local function attackerOf(hit: PlayerHit?): ServerPlayer?
    local attacker: any = if hit then hit.attacker else nil
    if not attacker or typeof(attacker) == "Character" then
        return nil
    end
    return attacker
end

-- The player a dying traitor hurt last, who's still alive and isn't
-- the one who stopped them.
local function savedFrom(traitor: ServerPlayer, killer: ServerPlayer): Person?
    local latest: { person: Person, at: number }? = nil
    for matchId, hurt in hurtBy[traitor.matchId] or {} do
        local player = Players.get(matchId)
        local isRecent = Timers.now() - hurt.at <= SAVE_SECONDS
        local isAlive = player ~= nil and player.isAlive and matchId ~= killer.matchId
        if isRecent and isAlive and (not latest or hurt.at > latest.at) then
            latest = hurt
        end
    end
    return if latest then latest.person else nil
end

-- A second kill moments after the first, by the same player in the
-- same way, joins it: "Bea blew up Alex and Cy."
local function joinsLastKill(killer: ServerPlayer, verb: string, about: string): Kill?
    local last = moments[#moments]
    local kill = if last then last.kill else nil
    if not last or not kill or secondsIn() - last.at > MULTI_KILL_SECONDS then
        return nil
    end
    local isSameKiller = kill.killer.matchId == killer.matchId and kill.verb == verb
    local isPlain = kill.about == "" and about == "" and not kill.saved
    return if isSameKiller and isPlain then kill else nil
end

local function countKill(killer: ServerPlayer)
    local counted = killsBy[killer.matchId] or { person = personOf(killer), count = 0 }
    counted.count += 1
    killsBy[killer.matchId] = counted
end

local function noteKill(killer: ServerPlayer, victim: ServerPlayer, hit: PlayerHit?)
    local killerRole = Roles.of(killer.matchId) or Roles.CREW
    local victimRole = Roles.of(victim.matchId) or Roles.CREW
    local kind = if hit then hit.kind else "other"
    local verb = VERBS[kind] or "killed"
    local about = aboutVictim(killerRole, victimRole)
    countKill(killer)
    local joined = joinsLastKill(killer, verb, about)
    if joined then
        table.insert(joined.victims, personOf(victim))
        return
    end
    local isSameSide = Roles.sideOf(killerRole) == Roles.sideOf(victimRole)
    local isTraitorStopped = victimRole == Roles.TRAITOR and not isSameSide
    local isHeadshot = hit ~= nil and hit.bodyPart == "head" and verb == "shot" and about == ""
    local kill: Kill = {
        killer = personOf(killer),
        victims = { personOf(victim) },
        verb = verb,
        how = if isHeadshot then " in the head" else "",
        about = about,
        saved = if isTraitorStopped then savedFrom(victim, killer) else nil,
        isFirst = not hasFirstBlood,
    }
    hasFirstBlood = true
    local weight = if isTraitorStopped
        then WEIGHTS.traitorDown
        elseif isSameSide then WEIGHTS.ownSide
        else WEIGHTS.kill
    note("", {}, weight).kill = kill
end

local function noteDeath(victim: ServerPlayer, hit: PlayerHit?)
    local kind = if hit then hit.kind else "other"
    local attacker = attackerOf(hit)
    local isOwnBlast = kind == "explosion" and attacker ~= nil and attacker.matchId == victim.matchId
    local death = DEATHS[kind] or "{1} died"
    local words = if isOwnBlast then "{1} blew themselves up." else death .. "."
    if Roles.of(victim.matchId) == Roles.TRAITOR then
        local traitorWords = string.gsub(words, "^{1}", "{1}, a traitor,")
        note(traitorWords, { personOf(victim) }, WEIGHTS.traitorDown)
    else
        note(words, { personOf(victim) }, WEIGHTS.died)
    end
end

Events.PlayerDamaged:connect(function(player, _amount, hit)
    local attacker = attackerOf(hit)
    if not isPlaying or not attacker or attacker.matchId == player.matchId then
        return
    end
    local isTraitorHurtingOthers = Roles.of(attacker.matchId) == Roles.TRAITOR
        and Roles.sideOf(Roles.of(player.matchId)) == Roles.CREW
    if isTraitorHurtingOthers then
        local hurt = hurtBy[attacker.matchId] or {}
        hurt[player.matchId] = { person = personOf(player), at = Timers.now() }
        hurtBy[attacker.matchId] = hurt
    end
end)

Events.PlayerDied:connect(function(player, hit)
    if not isPlaying or not Roles.of(player.matchId) then
        return
    end
    bodies[player.matchId] = { person = personOf(player), diedAt = secondsIn(), isFound = false }
    local killer = attackerOf(hit)
    deaths[player.matchId] = {
        at = secondsIn(),
        kind = if hit then hit.kind else "other",
        killer = if killer and killer.matchId ~= player.matchId then personOf(killer) else nil,
        killerRole = if killer then Roles.of(killer.matchId) or "" else "",
        isOwnBlast = hit ~= nil and hit.kind == "explosion" and killer ~= nil
            and killer.matchId == player.matchId,
    }
    if killer and killer.matchId ~= player.matchId then
        noteKill(killer, player, hit)
    else
        noteDeath(player, hit)
    end
end)

Messages.listen("traitor:body_found", function(data: any)
    local body = if isPlaying and type(data) == "table" then bodies[data.matchId] else nil
    local finder = if body and type(data.finder) == "string" then Players.get(data.finder) else nil
    if not body or not finder then
        return
    end
    body.isFound = true
    note("{1} found {2}'s body.", { personOf(finder), body.person }, WEIGHTS.found)
end)

Events.PlayerLeft:connect(function(player)
    if not isPlaying or not Roles.of(player.matchId) or bodies[player.matchId] then
        return
    end
    if Roles.of(player.matchId) == Roles.TRAITOR then
        note("{1}, a traitor, left the game.", { personOf(player) }, WEIGHTS.traitorLeft)
    else
        note("{1} left the game.", { personOf(player) }, WEIGHTS.left)
    end
end)

-- Another mod's moment. The words are kept as they are, cut to a
-- line; {1} to {4} name the players listed, by user id.
Messages.listen("traitor:story_line", function(data: any)
    local isLine = type(data) == "table" and type(data.text) == "string"
    if not isPlaying or modLines >= MOST_MOD_LINES or not isLine then
        return
    end
    local people: { Person } = {}
    if type(data.players) == "table" then
        for index, matchId in data.players do
            local player = if type(matchId) == "string" then Players.get(matchId) else nil
            if player and index <= MOST_MOD_PLAYERS then
                table.insert(people, personOf(player))
            end
        end
    end
    modLines += 1
    note(string.sub(data.text, 1, LONGEST_MOD_LINE), people, WEIGHTS.modLine)
end)

-- ============================================================
-- 4. Picking the moments
-- ============================================================

local function weightOf(moment: Moment): number
    local kill = moment.kill
    if moment.isEnding then
        return WEIGHTS.ending
    elseif kill and kill.isFirst then
        return WEIGHTS.firstBlood
    elseif kill and kill.saved then
        return WEIGHTS.save
    end
    return moment.weight
end

local function killWords(kill: Kill): (string, { Person })
    local people = { kill.killer }
    local victimWords = {}
    for _, victim in kill.victims do
        table.insert(people, victim)
        table.insert(victimWords, placeholder(#people))
    end
    local words = "{1} " .. kill.verb .. " " .. listed(victimWords) .. kill.how .. kill.about
    local saved = kill.saved
    if saved then
        table.insert(people, saved)
        words ..= ", just in time to save " .. placeholder(#people)
    end
    words ..= "."
    return if kill.isFirst then "First blood: " .. words else words, people
end

local function wordsOf(moment: Moment): (string, { Person })
    local kill = moment.kill
    local words, people = moment.words, moment.people
    if kill then
        words, people = killWords(kill)
    end
    return if moment.isEnding then words .. " That ended the round." else words, people
end

local function earlierFirst(first: Moment, second: Moment): boolean
    if first.at ~= second.at then
        return first.at < second.at
    end
    return first.order < second.order
end

local function told(): { Moment }
    local ranked = table.clone(moments)
    table.sort(ranked, function(first, second)
        local firstWeight, secondWeight = weightOf(first), weightOf(second)
        if firstWeight ~= secondWeight then
            return firstWeight > secondWeight
        end
        return earlierFirst(first, second)
    end)
    local kept = table.move(ranked, 1, math.min(#ranked, MOST_MOMENTS), 1, {})
    table.sort(kept, earlierFirst)
    return kept
end

-- The moment that won it, when the round ended right after one (and
-- not because time ran out).
local function markEnding()
    local last = moments[#moments]
    local isWon = winner ~= "" and not isTimeUp
    if last and isWon and secondsIn() - last.at <= ENDING_SECONDS then
        last.isEnding = true
    end
end

-- ============================================================
-- 5. The lines after the moments
-- ============================================================

-- A line with no time of its own, told after the moments.
local function afterLine(words: string, people: { Person }): Moment
    return { at = 0, order = 0, weight = 0, words = words, people = people }
end

local function closeCall(): Moment?
    local closest: ServerPlayer? = nil
    for matchId in Roles.all() do
        local player = Players.get(matchId)
        local isClose = player ~= nil and player.isAlive and player.health <= CLOSE_CALL_HEALTH
        if player and isClose and (not closest or player.health < closest.health) then
            closest = player
        end
    end
    if not closest then
        return nil
    end
    local health = math.max(1, math.floor(closest.health))
    return afterLine(string.format(CLOSE_CALL_WORDS, health), { personOf(closest) })
end

local function mostKills(): Moment?
    local best: { person: Person, count: number }? = nil
    local isShared = false
    for _, counted in killsBy do
        if not best or counted.count > best.count then
            best, isShared = counted, false
        elseif counted.count == best.count then
            isShared = true
        end
    end
    if not best or best.count < 2 or isShared then
        return nil
    end
    return afterLine(string.format(MOST_KILLS_WORDS, best.count), { best.person })
end

local function unfound(): Moment?
    local people: { Person } = {}
    local words: { string } = {}
    for _, body in bodies do
        if not body.isFound and secondsIn() - body.diedAt >= UNFOUND_SECONDS then
            table.insert(people, body.person)
            table.insert(words, placeholder(#people))
        end
    end
    if #people == 0 then
        return nil
    end
    local text = if #people == 1
        then "Nobody found {1}'s body."
        else `Nobody found the bodies of {listed(words)}.`
    return afterLine(text, people)
end

local function notes(): { Moment }
    local found: { Moment } = {}
    for _, lineFor in { closeCall, mostKills, unfound } do
        local line = lineFor()
        if line and #found < MOST_NOTES then
            table.insert(found, line)
        end
    end
    return found
end

-- ============================================================
-- 6. Telling everyone, once it's over
-- ============================================================

-- Every name the story uses, once each, and each line's own {1}, {2}
-- turned into places in that list.
local function storyNames()
    local names: { string } = {}
    local matchIds: { string } = {}
    local placeOf: { [string]: number } = {}
    local function place(moment: Moment): (string, string)
        local words, people = wordsOf(moment)
        local shared = string.gsub(words, "{(%d+)}", function(index: string): string
            local person = people[tonumber(index) or 0]
            if not person then
                return "someone"
            end
            local at = placeOf[person.matchId]
            if not at then
                table.insert(names, person.name)
                table.insert(matchIds, person.matchId)
                at = #names
                placeOf[person.matchId] = at
            end
            return placeholder(at)
        end)
        local written = string.gsub(words, "{(%d+)}", function(index: string): string
            local person = people[tonumber(index) or 0]
            return if person then person.name else "someone"
        end)
        return shared, written
    end
    return names, matchIds, place
end

-- The line only one player sees: how their round ended.
local function yourLine(player: ServerPlayer): Moment?
    local death = deaths[player.matchId]
    if not death then
        if not Roles.of(player.matchId) then
            return nil
        end
        local kills = killsBy[player.matchId]
        local count = if kills then kills.count else 0
        local words = if count == 0
            then "You made it to the end."
            else `You made it to the end, with {count} {if count == 1 then "kill" else "kills"}.`
        return afterLine(words, {})
    end
    local when = ` at {Shared.clock(death.at)}.`
    local killer = death.killer
    if killer then
        local role = KILLER_ROLES[death.killerRole] or ""
        local how = VERBS_TO_YOU[death.kind] or "killed you"
        return afterLine("{1}" .. role .. " " .. how .. when, { killer })
    end
    local how = if death.isOwnBlast
        then "You blew yourself up"
        else DEATHS_TO_YOU[death.kind] or "You died"
    return afterLine(how .. when, {})
end

local function tell()
    markEnding()
    local names, matchIds, place = storyNames()
    local times, lines, written = {}, {}, {}
    for _, moment in told() do
        local shared, plain = place(moment)
        table.insert(times, math.floor(moment.at))
        table.insert(lines, shared)
        table.insert(written, `{Shared.clock(moment.at)} {plain}`)
    end
    local after, writtenAfter = {}, {}
    for _, moment in notes() do
        local shared, plain = place(moment)
        table.insert(after, shared)
        table.insert(writtenAfter, plain)
    end
    local yours: { [string]: string } = {}
    for _, player in Players.all() do
        local line = yourLine(player)
        yours[player.matchId] = if line then (place(line)) else ""
    end
    local lasted = math.floor(secondsIn())
    for _, player in Players.all() do
        Net.sendTo(Shared.Story, player, {
            winner = winner,
            why = why,
            seconds = lasted,
            times = times,
            lines = lines,
            notes = after,
            you = yours[player.matchId] or "",
            names = names,
            matchIds = matchIds,
        })
    end
    Messages.post("traitor:story", {
        winner = winner,
        why = why,
        seconds = lasted,
        lines = written,
        notes = writtenAfter,
    })
end

local function startRound()
    isPlaying = true
    startedAt = Timers.now()
    moments, killsBy, hurtBy, bodies, deaths = {}, {}, {}, {}, {}
    winner, why, modLines = "", "", 0
    hasFirstBlood, isTimeUp = false, false
end

Messages.listen("traitor:won", function(data: any)
    if isPlaying and type(data) == "table" then
        winner = if type(data.winner) == "string" then data.winner else ""
        why = if type(data.why) == "string" then data.why else ""
    end
end)

Messages.listen("traitor:time_up", function()
    isTimeUp = isPlaying
end)

Messages.listen(Topics.EndRound, function(data: Topics.EndRound)
    if isPlaying and why == "" and data.why then
        why = data.why
    end
end)

Messages.listen("traitor:phase", function(data: any)
    if data.phase == Shared.PLAYING then
        startRound()
    elseif data.phase == Shared.OVER and isPlaying then
        tell()
        isPlaying = false
    else
        isPlaying = false
    end
end)
