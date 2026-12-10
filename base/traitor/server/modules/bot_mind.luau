--!strict

-- ============================================================
-- Traitor bots: what each bot knows
-- ============================================================
-- A bot's mind holds only what it found out the way a person would:
-- who it saw and where, the bodies it came across, what it heard,
-- what it was told in chat, and what its own role says (a traitor
-- knows the other traitors). Nothing here is filled in from the
-- server's own knowledge of who is what. Every part of the bot reads
-- and writes the same mind, and it's cleared when a round starts.
-- ============================================================

export type Sighting = {
    at: number,
    position: vector,
    -- What they held, as it looks: the quiet pistol looks like the
    -- pistol it's made from.
    looks: string,
    isMoving: boolean,
}

export type KnownBody = {
    matchId: string,
    position: vector,
    seenAt: number,
    isFound: boolean,
    -- Who searched it, as the chat told everyone.
    foundBy: string?,
}

export type Noise = { kind: string, position: vector, at: number }
export type Hazard = { position: vector, radius: number, untilAt: number }

-- Something the bot just found out that it may want to act on or
-- say: kind is "kill" or "attack" (it saw subject hurt victim for no
-- reason it knows of), "hurt" (subject hurt the bot), "gear" (it saw
-- subject with traitor gear), "drag" (it saw subject drag off a body
-- nobody has searched), "clean" (it saw subject wipe up blood),
-- "quiet" (it saw subject fire a quiet
-- pistol, which only a traitor buys), "body" (it
-- found victim's body, and subject, if any, was close by), "proven"
-- (victim's body showed subject is a traitor), or "accused" (subject
-- said in chat that the bot is a traitor).
export type News = { kind: string, subject: string?, victim: string?, at: number }
-- A try at taking something lying around: which, since when, and when
-- it last went for it.
export type Try = { id: number, since: number, lastAt: number }
export type Search = { matchId: string, since: number, lastAt: number }

export type Mind = {
    matchId: string,
    nextThinkAt: number,
    lastThinkAt: number,
    -- What it saw: the last sighting of each person, and who it saw on
    -- its latest look.
    sightings: { [string]: Sighting },
    inView: { [string]: boolean },
    lookedAt: number,
    checkedAt: { [string]: number },
    bodies: { [string]: KnownBody },
    pickups: { [number]: vector },
    -- What it's trying to take or search, and the things it gave up
    -- on, with when it may try them again.
    goingFor: Try?,
    outOfReach: { [number]: number },
    searching: Search?,
    noises: { Noise },
    hazards: { Hazard },
    glanceAt: number,
    glanceUntil: number,
    glance: vector?,
    noticedAt: number,
    -- What it makes of people: how suspicious each is, who's proven
    -- ("traitor" or "clear"), who hurt it and when, and the attacks it
    -- saw, by victim, then attacker.
    suspicion: { [string]: number },
    proven: { [string]: string },
    hurtBy: { [string]: number },
    attacks: { [string]: { [string]: number } },
    killers: { [string]: string },
    struck: { [string]: { by: string, at: number } },
    -- What it was told: who accused whom and when (by speaker, then
    -- subject), and who was said to have killed whom (by victim).
    accused: { [string]: { [string]: number } },
    toldKillers: { [string]: { [string]: boolean } },
    firedAt: { [string]: number },
    news: { News },
    -- When it last read each claim in chat, by kind and subject
    -- ("killed:user_3"), so it doesn't say what was just said.
    heardClaims: { [string]: number },
    -- When it was last hurt, and roughly where from.
    hurtAt: number,
    threatSpot: vector?,
    -- Fighting: who it's aiming at, since when, and when its first shot
    -- may come.
    target: string?,
    targetSince: number,
    reactAt: number,
    aimsAtHead: boolean,
    burstUntil: number,
    strafe: number,
    strafeUntil: number,
    -- Walking: where to, why, and whether it's getting anywhere.
    goal: vector?,
    goalKind: string,
    goalSince: number,
    -- Whether it feels like company or wandering off for now, and the
    -- last gunfire it thought about going to see.
    wantsCompany: boolean,
    moodUntil: number,
    weighedNoiseAt: number,
    lastSpot: vector,
    lastSpotAt: number,
    stuckAt: number,
    isPressingUse: boolean,
    -- Talking: when it last spoke, and when it last said each thing.
    saidAt: number,
    said: { [string]: number },
    -- A traitor's plan: who it's after, since when, when it began to
    -- strike, when it last looked behind it, when it may try again, who
    -- saw it attack, and who has it in for it (an accuser, a witness).
    prey: string?,
    preySince: number,
    strikeAt: number,
    checkedBehindAt: number,
    retryAt: number,
    seenAttackingBy: { [string]: number },
    rivals: { [string]: boolean },
    hasBoughtCharge: boolean,
    -- The body it's dragging out of sight, since when, where to, and
    -- where it lay.
    hiding: { body: string, since: number, spot: vector?, from: vector }?,
    -- The marks it has seen (blood, casings...), by id, and the ones
    -- it's cleaning up after itself: the mark it pressed use on and
    -- when, and whether that press started a wipe.
    evidence: { [number]: { kind: string, position: vector } },
    cleaning: { marks: { number }, since: number, pressedOn: number?, pressedAt: number, isWiping: boolean }?,
    -- A partner who called for help on the team chat, and when.
    helpFrom: string?,
    helpAt: number,
    -- The inspector's tools: whether it has shopped, who the dart
    -- marked and until when, and the med kit it set down. And the
    -- people it went looking for, by when it last saw them there.
    hasShopped: boolean,
    tracking: string?,
    trackingUntil: number,
    medKit: number?,
    lookedFor: { [string]: number },
}

local minds: { [string]: Mind } = {}

local function fresh(matchId: string): Mind
    return {
        matchId = matchId,
        nextThinkAt = 0,
        lastThinkAt = 0,
        sightings = {},
        inView = {},
        lookedAt = 0,
        checkedAt = {},
        bodies = {},
        pickups = {},
        goingFor = nil,
        outOfReach = {},
        searching = nil,
        noises = {},
        hazards = {},
        glanceAt = 0,
        glanceUntil = 0,
        glance = nil,
        noticedAt = 0,
        suspicion = {},
        proven = {},
        hurtBy = {},
        attacks = {},
        killers = {},
        struck = {},
        accused = {},
        toldKillers = {},
        firedAt = {},
        news = {},
        heardClaims = {},
        hurtAt = -math.huge,
        threatSpot = nil,
        target = nil,
        targetSince = 0,
        reactAt = 0,
        aimsAtHead = false,
        burstUntil = 0,
        strafe = 1,
        strafeUntil = 0,
        goal = nil,
        goalKind = "",
        goalSince = 0,
        wantsCompany = true,
        moodUntil = 0,
        weighedNoiseAt = -math.huge,
        lastSpot = vector.zero,
        lastSpotAt = 0,
        stuckAt = -math.huge,
        isPressingUse = false,
        saidAt = -math.huge,
        said = {},
        prey = nil,
        preySince = 0,
        strikeAt = 0,
        checkedBehindAt = -math.huge,
        retryAt = 0,
        seenAttackingBy = {},
        rivals = {},
        hasBoughtCharge = false,
        hiding = nil,
        evidence = {},
        cleaning = nil,
        helpFrom = nil,
        helpAt = -math.huge,
        hasShopped = false,
        tracking = nil,
        trackingUntil = 0,
        medKit = nil,
        lookedFor = {},
    }
end

local BotMind = {}

function BotMind.add(matchId: string): Mind
    local mind = fresh(matchId)
    minds[matchId] = mind
    return mind
end

function BotMind.remove(matchId: string)
    minds[matchId] = nil
end

function BotMind.get(matchId: string): Mind?
    return minds[matchId]
end

function BotMind.all(): { [string]: Mind }
    return minds
end

function BotMind.count(): number
    local count = 0
    for _ in minds do
        count += 1
    end
    return count
end

-- A new round: everything it knew is forgotten, as a person starts
-- each round knowing nothing about anyone.
function BotMind.forget(mind: Mind)
    local thinkAt = mind.nextThinkAt
    local cleared: { [string]: any } = fresh(mind.matchId) :: any
    local kept: { [string]: any } = mind :: any
    table.clear(kept)
    for key, value in cleared do
        kept[key] = value
    end
    mind.nextThinkAt = thinkAt
end

return BotMind
