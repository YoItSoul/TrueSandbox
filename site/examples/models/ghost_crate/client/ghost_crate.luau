--!strict

-- A see-through copy of a large crate beside the pile, like a ghost that shows where a crate
-- would go. Only you see it, and nothing bumps into it.
local ghost = Models.preview("crates:crate_large", vector.create(1.8, 0.525, -6), { rotation = vector.create(0, 25, 0) })
ghost.seeThrough = 0.6
