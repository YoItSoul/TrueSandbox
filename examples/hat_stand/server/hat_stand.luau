--!strict

-- A character wearing a crate for a hat, turning to look around every two seconds, and a lantern
-- hanging off a post. On a body with a rig, give the hat { bone = "head" } instead of an offset
-- and it follows the head through every animation.

local HAT_ABOVE_MIDDLE = vector.create(0, 1.15, 0)
local LOOK_SECONDS = 2

local stand = Characters.spawn(vector.create(2, 1, -6), { name = "Hat Stand" })
local hat = Entities.spawn("crate_small", stand.position + HAT_ABOVE_MIDDLE)
hat:attachTo(stand, { offset = HAT_ABOVE_MIDDLE, rotation = vector.create(0, 45, 0), scale = 0.8 })

local post = Entities.spawn("crate_large", vector.create(-2, 1, -6), { frozen = true })
local lantern = Entities.spawn("crate_small", post.position)
lantern:attachTo(post, { offset = vector.create(0.6, 0.2, 0), scale = 0.5, collide = true })

local looks = { vector.create(-1, 0, 0), vector.create(0, 0, 1), vector.create(1, 0, 0), vector.create(0, 0, -1) }
local next = 1
Timers.every(LOOK_SECONDS, function()
    stand:lookAt(stand.eyePosition + looks[next])
    next = next % #looks + 1
end)
