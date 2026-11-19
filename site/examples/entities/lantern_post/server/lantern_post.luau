--!strict

-- A small crate hanging off the side of a big one, like a lantern on a post. It stays where
-- it's attached, and collide keeps it solid, so you can bump into it.
local post = Entities.spawn("crate_large", vector.create(-2.5, 0.525, -6), { frozen = true })
local lantern = Entities.spawn("crate_small", post.position)
lantern:attachTo(post, { offset = vector.create(0.75, 0.3, 0), scale = 0.5, collide = true })
