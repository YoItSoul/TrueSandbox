--!strict

local OddWeapons = require("../shared/weapons")

local FUSE_SECONDS = 3

Weapons.onFire(OddWeapons.Railgun, function(shot)
    shot:beam({
        damage = shot.damage * shot.charge,
        push = 30 * shot.charge,
        style = "laser",
        width = 0.02 + 0.08 * shot.charge,
        brightness = 2 + 6 * shot.charge,
        color = { r = 0.4, g = 0.8, b = 1, a = 1 },
    })
end)

Weapons.onFire(OddWeapons.HandGrenade, function(shot)
    local thrown = shot:throw({ model = "grenade_basic", speed = 14, spin = 540 })
    Timers.after(FUSE_SECONDS, function()
        if thrown:isValid() then
            Damage.explode({ preset = "frag", position = thrown.position, owner = shot.player })
            thrown:destroy()
        end
    end)
end)
