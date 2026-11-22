--!strict

-- ============================================================
-- Traitor: marks and buying gear
-- ============================================================
-- Traitors and the inspector start each round with a few marks, and
-- earn one for each player on the other side they kill. They spend
-- them in the gear menu (C). A player's marks are the value
-- "traitor:marks", which only they can see. The server checks every
-- purchase: right role, alive, playing, enough marks, and not already
-- carrying one. "traitor:bought" { player, item } is posted after
-- each, and "traitor:buy" { player, item } buys for another mod's
-- player.
--
-- What's bought goes with the buyer's weapons and stays put away:
-- nothing is drawn, nothing is heard, and nobody else is told. The
-- buyer takes it out when they choose (server/gear_tools.luau).
-- ============================================================

local Shared = require("../shared/traitor")
local Gear = require("../shared/gear")
-- The gear's weapons and tools, defined on both sides.
require("../shared/gear_weapons")
local Roles = require("./modules/roles")

local PUT_AWAY = table.freeze({ draw = false } :: GiveWeaponOptions)

local OWNER: ValueOptions = { visibleTo = "owner" }

local isPlaying = false

local function marksOf(player: ServerPlayer): number
    return player:getValue("traitor:marks", 0)
end

local function setMarks(player: ServerPlayer, marks: number?)
    player:setValue("traitor:marks", marks, OWNER)
end

Messages.listen("traitor:phase", function(data: any)
    isPlaying = data.phase == Shared.PLAYING
    if data.phase ~= Shared.PLAYING then
        for _, player in Players.all() do
            setMarks(player, nil)
        end
    end
end)

Messages.listen("traitor:roles_dealt", function(data: any)
    for matchId, role in data.roles do
        local player = Players.get(matchId)
        if player and role ~= Roles.CREW then
            setMarks(player, Gear.STARTING_MARKS)
        end
    end
end)

-- A mark for every player on the other side you kill.
Events.PlayerDied:connect(function(player, hit)
    local attacker: any = if hit then hit.attacker else nil
    if not isPlaying or not attacker or typeof(attacker) == "Character" then
        return
    end
    local killer: ServerPlayer = attacker
    local killerRole = Roles.of(killer.matchId)
    local isEnemy = Roles.sideOf(killerRole) ~= Roles.sideOf(Roles.of(player.matchId))
    if killerRole and killerRole ~= Roles.CREW and isEnemy and killer.matchId ~= player.matchId then
        setMarks(killer, marksOf(killer) + 1)
    end
end)

local function refuse(player: ServerPlayer, item: Gear.Item, why: string)
    Net.sendTo(Gear.Bought, player, { item = item.name, isBought = false, text = why })
end

-- Why the player can't have the item now, or nil when they can. One
-- of each at a time: a used one can be bought again.
local function problemWith(player: ServerPlayer, item: Gear.Item, weapon: WeaponDescriptor): string?
    local title = string.lower(item.title)
    if player:hasWeapon(weapon) then
        return `You already have the {title}.`
    elseif marksOf(player) < item.cost then
        return `You don't have enough marks for the {title}.`
    end
    return nil
end

local function buy(player: ServerPlayer, name: string)
    local item = Gear.find(name)
    local isInRound = isPlaying and player.isAlive and not player.isSpectating
    if not item or not isInRound or Roles.of(player.matchId) ~= item.role then
        return
    end
    local weapon = Weapons.get(item.name)
    if not weapon then
        refuse(player, item, `There's no {string.lower(item.title)} in this game.`)
        return
    end
    local problem = problemWith(player, item, weapon)
    if problem then
        refuse(player, item, problem)
        return
    end
    player:giveWeapon(weapon, PUT_AWAY)
    setMarks(player, marksOf(player) - item.cost)
    local text = `You got the {string.lower(item.title)}.`
    Net.sendTo(Gear.Bought, player, { item = item.name, isBought = true, text = text })
    Messages.post("traitor:bought", { player = player.matchId, item = item.name })
end

Net.listen(Gear.Buy, function(player, data)
    buy(player, data.item)
end)

-- Another mod's player (a bot, say) buys: "traitor:buy" { player, item }.
Messages.listen("traitor:buy", function(data: any)
    local player = if type(data) == "table" and type(data.player) == "string" then Players.get(data.player) else nil
    if player and type(data.item) == "string" then
        buy(player, data.item)
    end
end)
