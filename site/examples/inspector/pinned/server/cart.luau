--!strict

-- A crate on two wheels' worth of blocks, welded and hinged, with a
-- value everyone can see, for the inspector to show.
local body = Entities.spawn("crates:crate_large", vector.create(0, 0.8, -3), { frozen = true, tags = { "cart" } })
local left = Entities.spawn("building_blocks:cube_25cm", vector.create(-0.7, 0.3, -3), { frozen = true })
local right = Entities.spawn("building_blocks:cube_25cm", vector.create(0.7, 0.3, -3), { frozen = true })
Physics.weld(body, left)
Physics.hinge(body, right, { axis = vector.create(1, 0, 0) })
body:setValue("cargo", "apples", { visibleTo = "everyone" })
body:setValue("load", 12, { visibleTo = "everyone" })
body.color = Color.new(0.85, 0.6, 0.35)
