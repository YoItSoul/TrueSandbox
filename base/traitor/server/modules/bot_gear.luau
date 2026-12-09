--!strict

-- ============================================================
-- Traitor bots: guns, ammo, and gear
-- ============================================================
-- A bot carries what a person could pick up: it remembers the guns
-- and ammo boxes it has seen lying around (bot_senses.luau), walks to
-- one it wants, looks at it, and presses use. It wants a gun when it
-- has none, a rifle or shotgun over a pistol, and ammo when it runs
-- low. Traitors and the inspector buy gear with their marks
-- ("traitor:buy", the same checks as the shop), take it out, look
-- where it should go, and click, like anyone.
-- ============================================================

local BotAim = require("./bot_aim")
local BotMind = require("./bot_mind")
local BotMoves = require("./bot_moves")
local BotSenses = require("./bot_senses")

type Mind = BotMind.Mind

local RANK: { [string]: number } = { primary = 3, secondary = 2 }
-- Guns that aren't for fighting, or that only the bot's plan should
-- take out.
local NOT_FOR_FIGHTING = { tracker_dart = true }
-- How long it keeps trying to take something before it gives up on
-- it, how long it then leaves it be, and how long it may be busy with
-- something else before going for it again is a new try.
local TAKE_SECONDS = 12
local OUT_OF_REACH_SECONDS = 15
local NEW_TRY_SECONDS = 2

local BotGear = {}

local function hasAmmo(weapon: ServerWeapon): boolean
    return weapon.magazineSize == 0 or weapon.ammo + weapon.reserveAmmo > 0
end

local function isGun(weapon: ServerWeapon): boolean
    return RANK[weapon.slot] ~= nil and weapon.magazineSize > 0 and not NOT_FOR_FIGHTING[weapon.name]
end

-- Its best gun that still has ammo: the quiet pistol first when asked
-- for, then a rifle or shotgun, then a pistol.
function BotGear.bestGun(bot: ServerPlayer, wantsQuiet: boolean): ServerWeapon?
    local best: ServerWeapon? = nil
    local bestRank = 0
    for _, weapon in bot.inventory do
        if not isGun(weapon) or not hasAmmo(weapon) then
            continue
        end
        if wantsQuiet and weapon.name == "quiet_pistol" then
            return weapon
        end
        local rank = RANK[weapon.slot]
        if rank > bestRank then
            best, bestRank = weapon, rank
        end
    end
    return best
end

function BotGear.melee(bot: ServerPlayer): ServerWeapon?
    for _, weapon in bot.inventory do
        if weapon.slot == "melee" then
            return weapon
        end
    end
    return nil
end

-- What it fights with: its best gun, or its crowbar.
function BotGear.weaponFor(bot: ServerPlayer, wantsQuiet: boolean): ServerWeapon?
    return BotGear.bestGun(bot, wantsQuiet) or BotGear.melee(bot)
end

function BotGear.hasGun(bot: ServerPlayer): boolean
    return BotGear.bestGun(bot, false) ~= nil
end

function BotGear.find(bot: ServerPlayer, name: string): ServerWeapon?
    for _, weapon in bot.inventory do
        if weapon.name == name then
            return weapon
        end
    end
    return nil
end

local function isLowOnAmmo(bot: ServerPlayer): boolean
    for _, weapon in bot.inventory do
        if isGun(weapon) and weapon.reserveAmmo < weapon.magazineSize then
            return true
        end
    end
    return false
end

local function hasPrimary(bot: ServerPlayer): boolean
    for _, weapon in bot.inventory do
        if weapon.slot == "primary" and hasAmmo(weapon) then
            return true
        end
    end
    return false
end

-- What each pickup is, read once: it never changes while it lies there.
type Kind = { isAmmo: boolean, weapon: WeaponDescriptor? }
local kinds: { [number]: Kind } = {}

Messages.listen("traitor:phase", function()
    table.clear(kinds)
end)

local function kindOf(pickup: ServerEntity): Kind
    local known = kinds[pickup.id]
    if known then
        return known
    end
    local name = pickup:getValue("traitor:weapon")
    local kind: Kind = {
        isAmmo = pickup:getValue("traitor:ammo_box") == true,
        weapon = if type(name) == "string" then Weapons.get(name) else nil,
    }
    kinds[pickup.id] = kind
    return kind
end

-- What a bot carries, as far as picking things up goes: read once for
-- all the pickups it weighs in one go.
type Carried = { isLowOnAmmo: boolean, hasGun: boolean, hasPrimary: boolean, names: { [string]: boolean } }

local function carriedBy(bot: ServerPlayer): Carried
    local names: { [string]: boolean } = {}
    for _, weapon in bot.inventory do
        names[weapon.name] = true
    end
    return { isLowOnAmmo = isLowOnAmmo(bot), hasGun = BotGear.hasGun(bot), hasPrimary = hasPrimary(bot), names = names }
end

-- Whether a thing lying there is worth walking to.
local function isWanted(carried: Carried, pickup: ServerEntity): boolean
    local kind = kindOf(pickup)
    if kind.isAmmo then
        return carried.isLowOnAmmo
    end
    local weapon = kind.weapon
    local isAGun = weapon ~= nil and RANK[weapon.slot] ~= nil and weapon.magazineSize > 0
    if not weapon or not isAGun or carried.names[weapon.name] then
        return false
    end
    return not carried.hasGun or (weapon.slot == "primary" and not carried.hasPrimary)
end

local function isOutOfReach(mind: Mind, id: number, now: number): boolean
    local leftUntil = mind.outOfReach[id]
    return leftUntil ~= nil and leftUntil > now
end

-- The closest thing it remembers lying around that it wants, within
-- `meters`, leaving out the ones it gave up on a moment ago. Things
-- that are gone are forgotten.
-- Only those in reach are looked at closely. The rest cost a lookup.
function BotGear.wantedPickup(mind: Mind, bot: ServerPlayer, meters: number): ServerEntity?
    local nearest: ServerEntity? = nil
    local nearestMeters = meters
    local now = Timers.now()
    local here = bot.position
    local carried: Carried? = nil
    for id, position in mind.pickups do
        if not BotSenses.isLying(id, now) then
            mind.pickups[id] = nil
            mind.outOfReach[id] = nil
            continue
        end
        local distance = vector.magnitude(position - here)
        local isWithin = distance < nearestMeters and not isOutOfReach(mind, id, now)
        local pickup = if isWithin then Entities.get(id) else nil
        carried = if pickup and not carried then carriedBy(bot) else carried
        if pickup and carried and isWanted(carried, pickup) then
            nearest, nearestMeters = pickup, distance
        end
    end
    return nearest
end

-- Its try at taking this one, carried on from a moment ago or new.
local function tryAt(mind: Mind, pickup: ServerEntity, now: number): BotMind.Try
    local current = mind.goingFor
    if current and current.id == pickup.id and now - current.lastAt <= NEW_TRY_SECONDS then
        current.lastAt = now
        return current
    end
    local fresh: BotMind.Try = { id = pickup.id, since = now, lastAt = now }
    mind.goingFor = fresh
    return fresh
end

-- Walks to it looking at it, and presses use once it's in reach. It
-- gives up for a while on one it can't walk to, got stuck on the way
-- to (with something else lying in the way, say), or hasn't got in a
-- while, and goes for another. Its clock isn't the goal's, which
-- starts again each time it walks on after getting stuck.
function BotGear.take(mind: Mind, bot: ServerPlayer, pickup: ServerEntity, seconds: number)
    BotAim.turn(bot, pickup.position - bot.eyePosition, seconds)
    if Use.targetOf(bot) == pickup then
        BotMoves.stop(mind, bot)
        bot.using = true
        return
    end
    local now = Timers.now()
    local try = tryAt(mind, pickup, now)
    local isHopeless = mind.stuckAt > try.since or now - try.since > TAKE_SECONDS
    if isHopeless or not BotMoves.go(mind, bot, pickup.position, "pickup") then
        mind.outOfReach[pickup.id] = now + OUT_OF_REACH_SECONDS
        mind.goingFor = nil
        BotMoves.stop(mind, bot)
    end
end

function BotGear.marksOf(bot: ServerPlayer): number
    return bot:getValue("traitor:marks", 0)
end

function BotGear.buy(bot: ServerPlayer, item: string)
    Messages.post("traitor:buy", { player = bot.matchId, item = item })
end

-- Takes a tool out, looks at the spot, and clicks. Gives back true
-- once the tool is gone, used.
function BotGear.place(bot: ServerPlayer, name: string, spot: vector, seconds: number): boolean
    local tool = BotGear.find(bot, name)
    if not tool then
        bot.triggerDown = false
        BotGear.putAway(bot)
        return true
    end
    if not tool.isActive then
        bot.triggerDown = false
        bot:equip(tool)
        return false
    end
    BotAim.turn(bot, spot - bot.eyePosition, seconds)
    bot.triggerDown = not bot.triggerDown
    return false
end

-- Puts a tool back and takes its gun out again, so it isn't left
-- walking round with a decoy in its hands for everyone to see.
function BotGear.putAway(bot: ServerPlayer)
    local held = bot.activeWeapon
    if not held or (held.slot ~= "utility" and held.name ~= "tracker_dart") then
        return
    end
    local weapon = BotGear.weaponFor(bot, false)
    if weapon then
        bot:equip(weapon)
    end
end

-- Reloads while nothing's going on, so a fight starts with a full gun.
function BotGear.reloadWhenCalm(bot: ServerPlayer)
    local held = bot.activeWeapon
    if held and held.magazineSize > 0 and held.ammo < held.magazineSize / 2 and held.reserveAmmo > 0 then
        bot:reload()
    end
end

return BotGear
