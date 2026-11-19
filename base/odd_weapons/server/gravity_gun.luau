--!strict

local OddWeapons = require("../shared/weapons")

local THROW_SPEED = 25
local HOLD_DISTANCE = 2.5

-- Picks up what it's fired at, and throws what it holds. It picks up
-- only what entity:allows the player to change, the game's rule for
-- whose things are whose (the hand, carry, and the tool gun ask it
-- too): never people or the map, and someone else's things only when
-- they share them, or while a game mode has protection off.
-- Only players have hands to hold things with, so characters firing
-- it do nothing.
Weapons.onFire(OddWeapons.GravityGun, function(shot)
    if typeof(shot.player) == "Character" then
        return
    end
    local player = shot.player :: ServerPlayer
    local weapon = player.activeWeapon
    if weapon then
        weapon.ammo = OddWeapons.GravityGun.magazineSize
    end
    if player.held then
        player:throw({ speed = THROW_SPEED })
        return
    end
    local target = shot:hitscan({ direction = shot.lookDirection, damage = 0 })
    local object = if target then target.entity else nil
    if object and object:allows(player) then
        player:grab(object, { distance = HOLD_DISTANCE })
    end
end)
