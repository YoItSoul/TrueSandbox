--!strict

-- ============================================================
-- Traitor bots: a traitor's talk and teamwork
-- ============================================================
-- A traitor bot talks like anyone. It tells the truth about what it
-- saw, unless that gives a partner away. Accused, it denies it, and
-- sometimes lies: "Bea is lying!", "It was Dee!". When someone says a
-- partner is a traitor, it sometimes covers for them ("Cy was with
-- me."). How often it lies goes with its skill.
--
-- Shot at, it calls for help on the team chat, which only traitors
-- read. A partner that reads it comes over: traitors see each other
-- through walls, so it knows where to go, and once there it fights
-- whoever it sees shooting at its partner.
-- ============================================================

local BotChat = require("./bot_chat")
local BotFight = require("./bot_fight")
local BotMind = require("./bot_mind")
local BotMoves = require("./bot_moves")
local BotRound = require("./bot_round")
local BotSkill = require("./bot_skill")
local BotWitnesses = require("./bot_witnesses")

type Mind = BotMind.Mind
type Moment = BotFight.Moment

-- How long a call for help counts, and how far it goes to answer.
local HELP_SECONDS = 10
local HELP_METERS = 40
local SCAPEGOAT_MEMORY_SECONDS = 30

local BotTraitorTalk = {}

local isPartner = BotWitnesses.isPartner

local function nameOf(matchId: string): string
    local player = Players.get(matchId)
    return if player then player.name else "someone"
end

-- Someone else it saw lately, to point at: never the one it's said to
-- have shot, who knows better.
local function scapegoat(mind: Mind, accuser: string, victim: string?): string?
    for id, sighting in mind.sightings do
        local isFree = id ~= accuser and id ~= victim and not isPartner(mind, id) and not BotRound.isInspector(id)
        if isFree and mind.bodies[id] == nil and Timers.now() - sighting.at < SCAPEGOAT_MEMORY_SECONDS then
            return id
        end
    end
    return nil
end

-- Accused: it denies it, and sometimes points somewhere else. The
-- accuser becomes someone it would rather see gone.
local function answer(mind: Mind, accuser: string, victim: string?)
    local lying = BotSkill.current().lying
    local roll = math.random()
    local other = scapegoat(mind, accuser, victim)
    mind.rivals[accuser] = true
    if other and roll < lying * 0.5 then
        BotChat.say(mind, `It was {nameOf(other)}!`)
    elseif roll < lying then
        BotChat.say(mind, `{nameOf(accuser)} is lying!`)
    else
        BotChat.say(mind, "Wasn't me.")
    end
end

-- What it says about what it just found out.
function BotTraitorTalk.sayNews(mind: Mind)
    local news = table.remove(mind.news, 1)
    if not news or not news.subject then
        return
    end
    local subject = news.subject
    if news.kind == "accused" then
        answer(mind, subject, news.victim)
    elseif isPartner(mind, subject) then
        return
    elseif news.kind == "kill" and news.victim then
        BotChat.say(mind, `{nameOf(subject)} killed {nameOf(news.victim)}!`)
    elseif news.kind == "hurt" then
        BotChat.say(mind, `{nameOf(subject)} is shooting me!`)
    end
end

-- A partner's call for help on the team chat, or someone saying a
-- partner is a traitor.
function BotTraitorTalk.heard(mind: Mind, speaker: string, claim: BotChat.Claim)
    if claim.kind == "help" and claim.isTeamLine and isPartner(mind, speaker) then
        mind.helpFrom = speaker
        mind.helpAt = Timers.now()
        return
    end
    local subject = claim.subject
    local isAccusation = claim.kind == "killed" or claim.kind == "traitor"
    -- Only a partner still alive is worth covering for: vouching for a
    -- dead traitor (its role tells it when one dies) gives itself away.
    local partner = if subject then Players.get(subject) else nil
    local isAlivePartner = partner ~= nil and partner.isAlive and isPartner(mind, partner.matchId)
    if subject and isAccusation and isAlivePartner and math.random() < BotSkill.current().lying * 0.5 then
        BotChat.say(mind, `{nameOf(subject)} was with me.`, false, function(): boolean
            local partnerNow = Players.get(subject)
            return partnerNow ~= nil and partnerNow.isAlive
        end)
    end
end

function BotTraitorTalk.callForHelp(mind: Mind, now: number)
    if now - mind.hurtAt < 1 then
        BotChat.say(mind, "Help!", true)
    end
end

-- Goes to a partner who called for help. Gives back true while it's
-- on its way.
function BotTraitorTalk.answerHelp(mind: Mind, bot: ServerPlayer, moment: Moment): boolean
    local partner = if mind.helpFrom then Players.get(mind.helpFrom) else nil
    if not partner or not partner.isAlive or moment.now - mind.helpAt > HELP_SECONDS then
        return false
    end
    if vector.magnitude(partner.position - bot.position) > HELP_METERS then
        return false
    end
    BotMoves.near(mind, bot, partner.position, 5, "help")
    return true
end

return BotTraitorTalk
