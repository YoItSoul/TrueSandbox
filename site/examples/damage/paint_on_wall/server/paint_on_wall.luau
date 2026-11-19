--!strict

-- Paintball: hits splat paint instead of blood. A dart hits the player in the back, and paint
-- sprays onto the wall in front of them.
Damage.setBlood({ style = "paint" })

local player = Players.all()[1]
Weapons.projectile({
    origin = player.eyePosition + vector.create(0, -0.3, 2),
    direction = vector.create(0, 0, -1),
    speed = 60,
    damage = 10,
})
