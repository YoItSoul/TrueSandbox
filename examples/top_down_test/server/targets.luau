--!strict

-- ============================================================
-- Targets, a pistol, and what each player is sent
-- ============================================================
-- Four characters stand east of spawn. Every player gets the basic
-- pistol. A hit lands on the server like any other (the player's game
-- only sends its aim, which the server checks like a look), and the
-- server tells everyone the target's new health. A target that falls
-- stands up again a few seconds later.
-- ============================================================

local Targets = require("../shared/targets")

local SPOTS = {
    vector.create(11, 1, -3),
    vector.create(11, 1, 0),
    vector.create(11, 1, 3),
    vector.create(11, 1, 6),
}
local BACK_AFTER_SECONDS = 3
local MOST_HEALTH = 60
local SIGHT = table.freeze({ radius = 30 } :: PlayerSight)

local standing: { [number]: Character } = {}

local function stateOf(character: Character): Targets.TargetState
    return { target = character.entity, name = character.name, health = character.health, maxHealth = character.maxHealth }
end

local function standUp(index: number)
    local character = Characters.spawn(SPOTS[index], { name = `Target {index}`, health = MOST_HEALTH })
    character:lookAt(vector.create(0, 1.6, SPOTS[index].z))
    standing[index] = character
    Net.broadcast(Targets.TargetChanged, stateOf(character))
end

for index in SPOTS do
    standUp(index)
end

local function indexOf(character: Character): number?
    for index, each in standing do
        if each.entity == character.entity then
            return index
        end
    end
    return nil
end

Events.CharacterDamaged:connect(function(character)
    if indexOf(character) then
        Net.broadcast(Targets.TargetChanged, stateOf(character))
    end
end)

Events.CharacterDied:connect(function(character)
    local index = indexOf(character)
    if not index then
        return
    end
    Timers.after(BACK_AFTER_SECONDS, function()
        if character:isValid() then
            character:destroy()
        end
        standUp(index :: number)
    end)
end)

-- Late joiners hear about every target that's standing.
Events.PlayerJoined:connect(function(player)
    for _, character in standing do
        if character:isValid() then
            Net.sendTo(Targets.TargetChanged, player, stateOf(character))
        end
    end
end)

-- ============================================================
-- The pistol, and sight from above
-- ============================================================
-- Positions are kept secret, and each player sees everyone within
-- 30 meters of their character: what the top-down view shows.

Players.setSecrets({ positions = true })

Events.PlayerSpawned:connect(function(player)
    player.sight = SIGHT
    local pistol = Weapons.get("basic_weapons:pistol_basic")
    if pistol and not player:hasWeapon(pistol) then
        player:giveWeapon(pistol)
    end
end)
