--!strict

-- ============================================================
-- The red barrel: it burns, then blows up
-- ============================================================
-- A red barrel takes damage from shots, melee hits, and blasts, like
-- any prop. Below a tenth of its health it catches fire, and the fire
-- burns it down 2 a second. At none left it blows up, with Base's
-- explosions mod's rocket blast (Damage.explode's "rocket" preset:
-- its fireball, its bang, damage, and push), and is gone. A blast that
-- reaches a barrel without finishing it sets it on fire, so a row of
-- barrels goes off one after another.
-- Its health is a value on it ("barrel_health"), so a saved barrel
-- comes back as hurt as it was.
-- ============================================================

local MODEL = "true:barrel_red"
local HEALTH = 60
local BURNS_BELOW = HEALTH * 0.1
local BURN_PER_SECOND = 2
local FIRE = "true:barrel_fire"
local FIRE_EVERY = 0.6 -- seconds: the flame (a 0.67 s loop) is played again this often while it burns
local FIRE_AT = vector.create(0, 0.44, 0) -- the barrel's lid, from its middle
local BLAST_DELAY = 0.1 -- a blast set off by a blast waits a moment, so a chain goes off in turn

type Barrel = { entity: ServerEntity, nextFire: number, isBlowingUp: boolean }

local barrels: { [number]: Barrel } = {}

local function healthOf(entity: ServerEntity): number
    local health = entity:getValue("barrel_health")
    return if type(health) == "number" then health else HEALTH
end

local function blowUp(barrel: Barrel)
    if barrel.isBlowingUp then
        return
    end
    barrel.isBlowingUp = true
    Timers.after(BLAST_DELAY, function()
        local entity = barrel.entity
        if not entity:isValid() then
            return
        end
        local at = entity.position
        barrels[entity.id] = nil
        entity:destroy()
        Damage.explode({ preset = "rocket", position = at })
    end)
end

local function isBurning(barrel: Barrel): boolean
    local entity = barrel.entity
    return entity:isValid() and not barrel.isBlowingUp and healthOf(entity) < BURNS_BELOW
end

-- Every tick while one burns: a burning barrel burns down, and its
-- fire keeps going. With none burning, nothing runs. A barrel catches
-- fire when it's hurt, or comes back from a save already burning.
local hurt: (barrel: Barrel, damage: number, ignites: boolean?) -> ()
local tickListener: Connection? = nil

local function everyTick(seconds: number)
    local now = Timers.now()
    local anyBurning = false
    for _, barrel in barrels do
        if isBurning(barrel) then
            anyBurning = true
            hurt(barrel, BURN_PER_SECOND * seconds)
            if now >= barrel.nextFire then
                barrel.nextFire = now + FIRE_EVERY
                Effects.play(FIRE, barrel.entity:toWorld(FIRE_AT), { attachTo = barrel.entity })
            end
        end
    end
    if not anyBurning and tickListener then
        tickListener:disconnect()
        tickListener = nil
    end
end

local function followFire(barrel: Barrel)
    if isBurning(barrel) and not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

function hurt(barrel: Barrel, damage: number, ignites: boolean?)
    local entity = barrel.entity
    local health = math.max(0, healthOf(entity) - damage)
    if ignites and health >= BURNS_BELOW then
        health = BURNS_BELOW - 0.01
    end
    entity:setValue("barrel_health", health)
    if health <= 0 then
        blowUp(barrel)
    end
    followFire(barrel)
end

local function watch(entity: ServerEntity)
    if entity.model == MODEL and not barrels[entity.id] then
        barrels[entity.id] = { entity = entity, nextFire = 0, isBlowingUp = false }
        followFire(barrels[entity.id])
    end
end

for _, entity in Entities.all() do
    watch(entity)
end
Events.EntitySpawned:connect(watch)
Events.EntityRemoved:connect(function(entity)
    barrels[entity.id] = nil
end)

Events.EntityHit:connect(function(hit)
    local barrel = barrels[hit.entity.id]
    if barrel and hit.damage > 0 then
        hurt(barrel, hit.damage, hit.kind == "explosion")
    end
end)


