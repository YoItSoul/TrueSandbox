--!strict

-- A dart hits the player in the back, and blood sprays onto the wall in front of them.
local player = Players.all()[1]
Weapons.projectile({
    origin = player.eyePosition + vector.create(0, -0.3, 2),
    direction = vector.create(0, 0, -1),
    speed = 60,
    damage = 10,
})
