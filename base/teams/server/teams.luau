--!strict

-- ============================================================
-- Teams
-- ============================================================
-- Base has no teams until a game mode asks for them:
--
--   Messages.post("teams:setup", { names = { "Blue", "Red" }, friendlyFire = false })
--
-- and "teams:off" takes them away again. A mode can dress each
-- team with a list of bodies to pick from (the ones whose mod
-- isn't loaded are skipped):
--
--   bodies = { Blue = { "kinemation_weapons:operator_body" }, Red = { ... } }
--
-- Any you leave out stay as they were; a value that doesn't fit is
-- left as it was, and one line in the log names it.
--
-- Everyone already here, and everyone who joins later, goes to the
-- smallest team. Bots count too, and ask for a team with
-- "teams:assign_bot" { entity }. With friendly fire off, shots
-- between teammates do nothing. Base's respawn, chat, and
-- scoreboard all follow the "team" value.
-- ============================================================

local Shared = require("../shared/teams")

type Settings = { names: { string }, friendlyFire: boolean, bodies: { [string]: { string } } }

local settings: Settings = { names = { "Blue", "Red" }, friendlyFire = false, bodies = {} }
-- No teams until a game mode posts "teams:setup".
local isOn = false

local function teamNames(): { string }
    return if isOn then settings.names else {}
end

local function uniformFor(team: string): string?
    local loaded = {}
    local listed = settings.bodies[team]
    for _, name in if type(listed) == "table" then listed else {} do
        if type(name) ~= "string" then
            continue
        end
        local mod = string.match(name, "^([%w_]+):")
        if mod == nil or Mod.isLoaded(mod) then
            table.insert(loaded, name)
        end
    end
    return if #loaded > 0 then loaded[math.random(1, #loaded)] else nil
end

local function teamOf(someone: any): any
    if typeof(someone) == "Character" then
        local character = someone :: Character
        return if character:isValid() then character.entity:getValue(Shared.TEAM) else nil
    end
    return someone:getValue(Shared.TEAM)
end

local function sizeOf(team: string): number
    local count = 0
    for _, player in Players.all() do
        if teamOf(player) == team then
            count += 1
        end
    end
    for _, character in Characters.all() do
        if character.entity:hasTag("bot") and teamOf(character) == team then
            count += 1
        end
    end
    return count
end

local function smallestTeam(): string?
    local smallest: string? = nil
    for _, team in teamNames() do
        if not smallest or sizeOf(team) < sizeOf(smallest) then
            smallest = team
        end
    end
    return smallest
end

local function assign(player: ServerPlayer)
    local team = smallestTeam()
    if team and player:getValue(Shared.TEAM) == nil then
        player:setValue(Shared.TEAM, team, { visibleTo = "everyone" })
        local uniform = uniformFor(team)
        if uniform then
            -- A uniform that didn't load leaves the game's own body on.
            pcall(function()
                player.body = uniform
            end)
        end
        Messages.post("teams:assigned", { player = player.matchId, team = team })
    end
end

Messages.takeSettings("teams:setup", settings, {
    changed = function()
        isOn = true
        for _, player in Players.all() do
            assign(player)
        end
    end,
})

Messages.listen("teams:off", function()
    isOn = false
    for _, player in Players.all() do
        player:removeValue(Shared.TEAM)
    end
end)

-- "teams:assign_bot" { entity }: the bot's entity, by its id.
type AssignBot = { entity: ServerEntity? }

local AssignBot: MessageDescriptor<AssignBot> = Messages.define("teams:assign_bot", {
    entity = "entity",
})

Messages.listen(AssignBot, function(data: AssignBot)
    local entity = data.entity
    local team = smallestTeam()
    if entity and team then
        entity:setValue(Shared.TEAM, team, { visibleTo = "everyone" })
        local uniform = uniformFor(team)
        for _, character in Characters.all() do
            if uniform and character:isValid() and character.entity == entity then
                pcall(function()
                    character.body = uniform
                end)
            end
        end
    end
end)

Events.PlayerJoined:connect(assign)

local function blockFriendlyFire(hit: any)
    local attacker: any = hit.attacker
    if settings.friendlyFire or attacker == nil or attacker == hit.target then
        return
    end
    local team = teamOf(hit.target)
    if team ~= nil and teamOf(attacker) == team then
        hit.damage = 0
    end
end

Events.PlayerHit:connect(blockFriendlyFire)
Events.CharacterHit:connect(blockFriendlyFire)
