--!strict

-- ============================================================
-- Traitor bots: a fight
-- ============================================================
-- What every bot does once it has decided to shoot someone, whatever
-- its role: take out its best gun (or its crowbar, and close in),
-- step side to side, aim, and fire (bot_aim.luau).
-- ============================================================

local BotAim = require("./bot_aim")
local BotGear = require("./bot_gear")
local BotMind = require("./bot_mind")
local BotMoves = require("./bot_moves")

type Mind = BotMind.Mind

-- What one think knows about the moment: the game's clock, how long
-- since this bot last thought, and everyone alive.
export type Moment = { now: number, seconds: number, people: { ServerPlayer } }

-- Without a gun, it only swings at someone this close.
local CRUSH_METERS = 4
-- Someone this close to the line of fire would be hit instead.
local IN_THE_WAY_METERS = 0.8
local BEHIND_TARGET_METERS = 6
-- It steps side to side only while it's being shot at: standing still
-- aims better.
local UNDER_FIRE_SECONDS = 3

local BotFight = {}

-- Whether anyone else stands in the line of fire, in front of the
-- target or just behind it, where a miss would go. Nothing solid is
-- between the bot and a target it sees, so anyone there is in plain
-- sight.
local function isSomeoneInTheWay(bot: ServerPlayer, target: ServerPlayer, moment: Moment): boolean
    local from = bot.eyePosition
    local toward = target.position - from
    local meters = vector.magnitude(toward)
    local direction = toward / math.max(meters, 0.01)
    for _, other in moment.people do
        if other == bot or other == target then
            continue
        end
        local offset = other.position - from
        local along = vector.dot(offset, direction)
        local isAlong = along > 0.5 and along < meters + BEHIND_TARGET_METERS
        if isAlong and vector.magnitude(offset - direction * along) < IN_THE_WAY_METERS then
            return true
        end
    end
    return false
end

-- Fights with one weapon in particular, like a traitor's quiet pistol.
function BotFight.fightWith(mind: Mind, bot: ServerPlayer, target: ServerPlayer, weapon: ServerWeapon, moment: Moment)
    local meters = vector.magnitude(target.position - bot.position)
    if weapon.slot == "melee" and meters > BotAim.MELEE_METERS then
        BotMoves.standStill(bot)
        BotMoves.go(mind, bot, target.position, "charge")
    elseif moment.now - mind.hurtAt < UNDER_FIRE_SECONDS then
        BotMoves.stop(mind, bot)
        BotMoves.strafe(mind, bot, moment.now)
    else
        BotMoves.stop(mind, bot)
        BotMoves.standStill(bot)
    end
    if isSomeoneInTheWay(bot, target, moment) then
        BotAim.track(mind, bot, target, weapon, moment.seconds)
    else
        BotAim.shoot(mind, bot, target, weapon, moment.seconds)
    end
end

-- Fights the target with its best gun, or with its crowbar when
-- they're close. Gives back false when it has nothing to fight with,
-- so it goes for a gun or cover instead.
function BotFight.fight(mind: Mind, bot: ServerPlayer, target: ServerPlayer, moment: Moment): boolean
    local isClose = vector.magnitude(target.position - bot.position) < CRUSH_METERS
    local weapon = BotGear.bestGun(bot, false) or (if isClose then BotGear.melee(bot) else nil)
    if not weapon then
        return false
    end
    BotFight.fightWith(mind, bot, target, weapon, moment)
    return true
end

-- Done fighting: trigger up, feet still.
function BotFight.calmDown(mind: Mind, bot: ServerPlayer)
    if mind.target ~= nil or bot.triggerDown then
        BotAim.holdFire(mind, bot)
    end
    BotMoves.standStill(bot)
end

-- The closest person it sees right now that `isEnemy` picks.
function BotFight.closestSeen(mind: Mind, bot: ServerPlayer, moment: Moment, isEnemy: (other: ServerPlayer) -> boolean): ServerPlayer?
    local closest: ServerPlayer? = nil
    local closestMeters = math.huge
    for _, other in moment.people do
        if other == bot or not mind.inView[other.matchId] then
            continue
        end
        local meters = vector.magnitude(other.position - bot.position)
        if meters < closestMeters and isEnemy(other) then
            closest, closestMeters = other, meters
        end
    end
    return closest
end

return BotFight
