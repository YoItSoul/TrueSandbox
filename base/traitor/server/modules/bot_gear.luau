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

type Mind = BotMind.Mind

local RANK: { [string]: number } = { primary = 3, secondary = 2 }
-- Guns that aren't for fighting, or that only the bot's plan should
-- take out.
local NOT_FOR_FIGHTING = { tracker_dart = true }
-- How long it keeps trying to take something before it gives up on it.
local TAKE_SECONDS = 12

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

-- Whether a thing lying there is worth walking to.
local function isWanted(bot: ServerPlayer, pickup: ServerEntity): boolean
    if pickup:getValue("traitor:ammo_box") == true then
        return isLowOnAmmo(bot)
    end
    local name = pickup:getValue("traitor:weapon")
    local weapon = if type(name) == "string" then Weapons.get(name) else nil
    local isAGun = weapon ~= nil and RANK[weapon.slot] ~= nil and weapon.magazineSize > 0
    if not weapon or not isAGun or bot:hasWeapon(weapon) then
        return false
    end
    return not BotGear.hasGun(bot) or (weapon.slot == "primary" and not hasPrimary(bot))
end

-- The closest thing it remembers lying around that it wants, within
-- `meters`. Things that are gone are forgotten.
function BotGear.wantedPickup(mind: Mind, bot: ServerPlayer, meters: number): ServerEntity?
    local nearest: ServerEntity? = nil
    local nearestMeters = meters
    for id, position in mind.pickups do
        local pickup = Entities.get(id)
        if not pickup or not pickup:isValid() then
            mind.pickups[id] = nil
            continue
        end
        local distance = vector.magnitude(position - bot.position)
        if distance < nearestMeters and isWanted(bot, pickup) then
            nearest, nearestMeters = pickup, distance
        end
    end
    return nearest
end

-- Walks to it looking at it, and presses use once it's in reach. One
-- it can't get to in a while is forgotten.
function BotGear.take(mind: Mind, bot: ServerPlayer, pickup: ServerEntity, seconds: number)
    BotAim.turn(bot, pickup.position - bot.eyePosition, seconds)
    if Use.targetOf(bot) == pickup then
        BotMoves.stop(mind, bot)
        bot.using = true
        return
    end
    if mind.goalKind == "pickup" and Timers.now() - mind.goalSince > TAKE_SECONDS then
        mind.pickups[pickup.id] = nil
        BotMoves.stop(mind, bot)
        return
    end
    BotMoves.go(mind, bot, pickup.position, "pickup")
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
