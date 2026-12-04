--!strict

local Kinds = require("../shared/kinds")
local Settings = require("./modules/settings")
local Zombie = require("./modules/zombie")

type Zombie = Zombie.Zombie
type Kind = Kinds.Kind

-- ============================================================
-- 1. Who zombies go for
-- ============================================================
-- Zombies are on their own side and notice everyone, so they go for
-- anyone alive who isn't a zombie (server/modules/zombie.luau). Players
-- count them as enemies too, which tells other characters' minds.
Characters.setRelation(Settings.SIDE, "players", "enemy")

local zombies: { [number]: Zombie } = {}
local count = 0

local function isModelLoaded(name: string): boolean
    local mod = string.match(name, "^([%w_]+):")
    return mod == nil or Mod.isLoaded(mod)
end

local function pickBody(): string?
    local loaded: { string } = {}
    for _, model in Settings.BODIES do
        if isModelLoaded(model) then
            table.insert(loaded, model)
        end
    end
    if #loaded > 0 then
        return loaded[math.random(1, #loaded)]
    end
    return if isModelLoaded(Settings.FALLBACK_BODY) then Settings.FALLBACK_BODY else nil
end

local function spawnZombie(position: vector, kind: Kind): Zombie?
    if count >= Settings.MOST_ZOMBIES then
        Log.warn(`zombies: at most {Settings.MOST_ZOMBIES} at once, so this one wasn't spawned.`)
        return nil
    end
    local zombie = Zombie.spawn(position, kind, pickBody(), Timers.now())
    zombies[zombie.character.entity.id] = zombie
    count += 1
    return zombie
end

local function forget(id: number)
    if zombies[id] then
        zombies[id] = nil
        count -= 1
    end
end

-- ============================================================
-- 2. Bringing zombies in
-- ============================================================
-- Other mods ask with "zombies:spawn" { x, y, z, kind?, facing? }, kind
-- being "walker" (the default) or "runner" and facing which way it looks
-- in degrees, and hear back on "zombies:spawned" { entity, kind }, so
-- they never need our code.
local ZombieSpawn = Messages.define("zombies:spawn", {
    x = "number",
    y = "number",
    z = "number",
    kind = "string?",
    facing = "number?",
})
local ZombieSpawned = Messages.define("zombies:spawned", { entity = "entity", kind = "string" })

Messages.listen(ZombieSpawn, function(data)
    local kind: Kind = if Kinds.isKind(data.kind) then data.kind :: any else "walker"
    local at = vector.create(data.x, data.y, data.z)
    local zombie = spawnZombie(at, kind)
    if zombie and data.facing then
        local radians = math.rad(data.facing)
        zombie.character:lookAt(at + vector.create(-math.sin(radians), 0, -math.cos(radians)) * 5)
    end
    if zombie then
        Messages.post(ZombieSpawned, { entity = zombie.character.entity, kind = kind })
    end
end)

-- The spawn menu spawns a small block where you aim
-- (shared/kinds.luau); the zombie climbs out of the ground there, facing
-- whoever spawned it.
for _, kind in Kinds.KINDS do
    Entities.define(kind, {
        model = Kinds.STAND_IN,
        frozen = true,
        onSpawned = function(standIn)
            local at = standIn.position
            local owner = standIn.owner
            standIn:destroy()
            local zombie = spawnZombie(at, kind)
            if zombie and owner then
                zombie.character:lookAt(owner.position)
            end
        end,
    })
end
Kinds.listInSpawnMenu()

-- ============================================================
-- 3. Thinking, hurting, dying
-- ============================================================
local sinceThought = 0

Events.FixedUpdate:connect(function(deltaSeconds)
    sinceThought += deltaSeconds
    if sinceThought < Settings.THINK_SECONDS then
        return
    end
    sinceThought %= Settings.THINK_SECONDS
    local now = Timers.now()
    for id, zombie in zombies do
        if zombie.character:isValid() and zombie.character.isAlive then
            Zombie.think(zombie, now)
        else
            forget(id)
        end
    end
end)

Events.CharacterDamaged:connect(function(character)
    local zombie = zombies[character.entity.id]
    if zombie and character.isAlive then
        Zombie.flinch(zombie, Timers.now())
    end
end)

Events.CharacterDied:connect(function(character)
    forget(character.entity.id)
end)
