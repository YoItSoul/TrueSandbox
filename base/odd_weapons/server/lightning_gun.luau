--!strict

local OddWeapons = require("../shared/weapons")

local CHAIN_JUMPS = 3
local CHAIN_RANGE = 7
local CHAIN_DAMAGE_KEPT = 0.6
local PROP_JOLT = 3
local CHEST_HEIGHT = vector.create(0, 1, 0)
local BOLT: BeamShotOptions = { style = "lightning", width = 0.5, duration = 0.18 }

local function nearestUnzapped(from: vector, zapped: { [number]: boolean }, shooter: number): ServerEntity?
    local nearest: ServerEntity? = nil
    local nearestDistance = CHAIN_RANGE
    for _, entity in Entities.inRadius(from, CHAIN_RANGE) do
        local distance = vector.magnitude(entity.position - from)
        if entity.id ~= shooter and not zapped[entity.id] and not entity:hasTag("projectile") and distance < nearestDistance then
            nearest = entity
            nearestDistance = distance
        end
    end
    return nearest
end

local function zap(target: ServerEntity, damage: number, shooter: Person?)
    local player = Players.fromEntity(target)
    if player then
        player:damage(damage, { attacker = shooter })
    else
        target:applyImpulse(vector.create(0, PROP_JOLT, 0))
    end
end

Weapons.onFire(OddWeapons.LightningGun, function(shot)
    local hit = shot:beam(BOLT)
    if not hit then
        return
    end
    local shooter = shot.player
    local zapped: { [number]: boolean } = {}
    if hit.entity then
        zapped[hit.entity.id] = true
    end
    local from = hit.point
    local damage = shot.damage
    for _ = 1, CHAIN_JUMPS do
        local target = nearestUnzapped(from, zapped, shot.player.id)
        if not target then
            return
        end
        damage *= CHAIN_DAMAGE_KEPT
        local to = if target:hasTag("player") then target.position + CHEST_HEIGHT else target.position
        Effects.beam(from, to, BOLT)
        zap(target, damage, shooter)
        zapped[target.id] = true
        from = to
    end
end)
