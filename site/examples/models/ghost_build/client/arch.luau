--!strict

-- A see-through arch of blocks: two posts and a beam across, as one
-- preview group. Turning the group turns the whole arch about its
-- position, and seeThrough fades every part at once.
local arch = Models.previewGroup({
    { model = "building_blocks:cube_50cm", offset = vector.create(-1.75, 0.25, 0) },
    { model = "building_blocks:cube_50cm", offset = vector.create(-1.75, 0.75, 0) },
    { model = "building_blocks:cube_50cm", offset = vector.create(1.75, 0.25, 0) },
    { model = "building_blocks:cube_50cm", offset = vector.create(1.75, 0.75, 0) },
    { model = "building_blocks:beam_4m", offset = vector.create(0, 1.1, 0), rotation = vector.create(0, 0, 90) },
}, vector.create(0, 0, -4))
arch.rotation = vector.create(0, 20, 0)
arch.seeThrough = 0.5
