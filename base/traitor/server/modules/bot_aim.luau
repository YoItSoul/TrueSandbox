--!strict

-- ============================================================
-- Traitor bots: aiming and shooting
-- ============================================================
-- A bot aims like a person, not like a cheat. It turns no faster
-- than its skill lets it. It waits a moment after first seeing a
-- target before it fires (its reaction time). Every shot goes a
-- little off where it means, more the farther the target is, more
-- while either of them moves, and more in the first second while its
-- aim settles. Automatic guns fire in short bursts, and other guns
-- one press at a time.
-- ============================================================

local BotMind = require("./bot_mind")
local BotSkill = require("./bot_skill")

type Mind = BotMind.Mind

local CHEST_BELOW_EYES = vector.create(0, 0.4, 0)
local HEAD_BELOW_EYES = vector.create(0, 0.08, 0)
-- A shot it lined up waits only this long.
local AMBUSH_SECONDS = 0.15
local UP = vector.create(0, 1, 0)
-- How close its view must be to where it means to shoot, in degrees.
local ON_TARGET_DEGREES = 6
local BURST_SECONDS = 0.45
local BURST_PAUSE_SECONDS = 0.25
-- How close a melee swing must be.
local MELEE_METERS = 1.9

local BotAim = {}

BotAim.MELEE_METERS = MELEE_METERS

-- A random number around 0, mostly within -1 and 1.
local function bellCurve(): number
    local first = math.max(1e-6, math.random())
    return math.sqrt(-2 * math.log(first)) * math.cos(2 * math.pi * math.random())
end

local function degreesBetween(first: vector, second: vector): number
    return math.deg(math.acos(math.clamp(vector.dot(vector.normalize(first), vector.normalize(second)), -1, 1)))
end

local function flatSpeed(velocity: vector): number
    return vector.magnitude(vector.create(velocity.x, 0, velocity.z))
end

-- Turns the bot's view toward a direction, no faster than it can turn.
function BotAim.turn(bot: ServerPlayer, direction: vector, seconds: number)
    if vector.magnitude(direction) < 1e-4 then
        return
    end
    local wanted = vector.normalize(direction)
    local current = vector.normalize(bot.lookDirection)
    local most = math.rad(BotSkill.current().turnDegrees * seconds)
    local angle = math.acos(math.clamp(vector.dot(current, wanted), -1, 1))
    if angle <= most then
        bot.lookDirection = wanted
        return
    end
    local across = wanted - current * vector.dot(current, wanted)
    if vector.magnitude(across) < 1e-4 then
        across = vector.create(-current.z, 0, current.x)
    end
    bot.lookDirection = current * math.cos(most) + vector.normalize(across) * math.sin(most)
end

-- How far off a shot goes, in degrees, for this target now.
local function missDegrees(mind: Mind, bot: ServerPlayer, target: ServerPlayer, now: number): number
    local skill = BotSkill.current()
    local meters = vector.magnitude(target.position - bot.position)
    local settling = math.clamp(1 - (now - mind.targetSince) / skill.settleSeconds, 0, 1)
    local degrees = skill.aimDegrees
        + skill.rangeDegrees * meters / 10
        + (if flatSpeed(bot.velocity) > 1 then skill.movingDegrees else 0)
        + skill.targetMovingDegrees * flatSpeed(target.velocity) / 5
    return degrees * (1 + 1.5 * settling)
end

local function offBy(direction: vector, degrees: number): vector
    local side = vector.cross(direction, UP)
    side = if vector.magnitude(side) < 1e-4 then vector.create(1, 0, 0) else vector.normalize(side)
    local up = vector.cross(side, direction)
    local spread = math.tan(math.rad(degrees / 2))
    return vector.normalize(direction + side * (bellCurve() * spread) + up * (bellCurve() * spread))
end

local function startOn(mind: Mind, target: ServerPlayer, now: number)
    local skill = BotSkill.current()
    mind.target = target.matchId
    mind.targetSince = now
    mind.aimsAtHead = false
    local reaction = skill.reactionSeconds + (math.random() * 2 - 1) * skill.reactionSpread
    mind.reactAt = now + math.max(0.05, reaction)
end

local function pull(mind: Mind, bot: ServerPlayer, gun: ServerWeapon, now: number)
    if gun.fireMode ~= "auto" then
        bot.triggerDown = not bot.triggerDown
        return
    end
    if now < mind.burstUntil then
        bot.triggerDown = true
    elseif now < mind.burstUntil + BURST_PAUSE_SECONDS then
        bot.triggerDown = false
    else
        mind.burstUntil = now + BURST_SECONDS * (0.6 + math.random() * 0.8)
        bot.triggerDown = true
    end
end

-- Takes the gun out, reloads, and turns toward the target with its
-- miss. Gives back where it means to shoot once it's ready to fire, or
-- nil while the gun comes out or reloads.
local function aim(mind: Mind, bot: ServerPlayer, target: ServerPlayer, gun: ServerWeapon, seconds: number): vector?
    local now = Timers.now()
    if mind.target ~= target.matchId then
        startOn(mind, target, now)
    end
    if not gun.isActive then
        bot.triggerDown = false
        bot:equip(gun)
        return nil
    end
    if gun.magazineSize > 0 and gun.ammo == 0 then
        bot.triggerDown = false
        bot:reload()
        return nil
    end
    local below = if mind.aimsAtHead then HEAD_BELOW_EYES else CHEST_BELOW_EYES
    local wanted = vector.normalize(target.eyePosition - below - bot.eyePosition)
    local aimed = offBy(wanted, missDegrees(mind, bot, target, now))
    BotAim.turn(bot, aimed, seconds)
    return aimed
end

-- Aims at the target and shoots when it can. It holds fire while the
-- gun comes out, while it reloads, before it has had time to react,
-- while its aim is still swinging round, and, with a melee weapon,
-- until it's close enough to swing.
function BotAim.shoot(mind: Mind, bot: ServerPlayer, target: ServerPlayer, gun: ServerWeapon, seconds: number)
    local aimed = aim(mind, bot, target, gun, seconds)
    if not aimed then
        return
    end
    local now = Timers.now()
    local isClose = gun.slot ~= "melee" or vector.magnitude(target.position - bot.position) <= MELEE_METERS
    if now >= mind.reactAt and isClose and degreesBetween(bot.lookDirection, aimed) < ON_TARGET_DEGREES then
        pull(mind, bot, gun, now)
    else
        bot.triggerDown = false
    end
end

-- Keeps its aim on the target without firing, as when someone steps
-- into the line of fire.
function BotAim.track(mind: Mind, bot: ServerPlayer, target: ServerPlayer, gun: ServerWeapon, seconds: number)
    aim(mind, bot, target, gun, seconds)
    bot.triggerDown = false
end

-- A shot it chose to take, at someone it has been watching: its aim
-- has already settled, it doesn't wait to react, and it goes for the
-- head, as a player lines up a shot on someone who hasn't seen them.
-- It still misses as often as its skill says.
function BotAim.ambush(mind: Mind, target: ServerPlayer)
    local now = Timers.now()
    mind.target = target.matchId
    mind.targetSince = now - BotSkill.current().settleSeconds
    mind.reactAt = now + AMBUSH_SECONDS
    mind.aimsAtHead = true
end

function BotAim.holdFire(mind: Mind, bot: ServerPlayer)
    bot.triggerDown = false
    mind.target = nil
end

return BotAim
