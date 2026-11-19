--!strict

local OddWeapons = require("../shared/weapons")

local BOMB_DELAY_SECONDS = 2

Weapons.onFire(OddWeapons.GrenadeLauncher, function(shot)
    shot:projectile({
        model = "cube_25cm",
        speed = 25,
        bounces = 4,
        bounciness = 0.4,
        lifetime = 2.5,
        onExpire = function(grenade)
            Damage.explode({ preset = "frag", position = grenade.position, owner = shot.player })
        end,
    })
end)

Weapons.onFire(OddWeapons.RocketLauncher, function(shot)
    shot:projectile({
        model = "beam_1m",
        modelRotation = vector.create(90, 0, 0),
        speed = 45,
        gravity = 0.05,
        lifetime = 8,
        onHit = function(rocket, _hit)
            Damage.explode({ preset = "rocket", position = rocket.position, owner = shot.player })
            rocket:destroy()
        end,
        onExpire = function(rocket)
            Damage.explode({ preset = "rocket", position = rocket.position, owner = shot.player })
        end,
    })
end)

Weapons.onFire(OddWeapons.BombMarker, function(shot)
    local mark = shot:hitscan({ damage = 0 })
    if not mark then
        return
    end
    local target = mark.point
    Timers.after(BOMB_DELAY_SECONDS, function()
        Damage.explode({ preset = "bomb", position = target, owner = shot.player })
    end)
end)
