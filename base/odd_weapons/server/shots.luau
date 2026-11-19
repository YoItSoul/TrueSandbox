--!strict

-- Guns whose shots aren't one plain bullet. Firing hooks run on the
-- server, where shots are checked.

local OddWeapons = require("../shared/weapons")

local PELLETS = 8

Weapons.onFire(OddWeapons.Shotgun, function(shot)
    for _ = 1, PELLETS do
        shot:hitscan({ spread = if shot.isAiming then 3 else 5 })
    end
end)

Weapons.onFire(OddWeapons.Crossbow, function(shot)
    shot:projectile({ model = "beam_1m", speed = 70, gravity = 0.3, damage = shot.damage, push = 4, stick = true, lifetime = 20 })
end)
