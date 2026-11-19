--!strict

-- A name over the pile of crates and a health bar under it, both always facing the camera at
-- the same size.
local above = vector.create(0, 3, -6)
UI.worldLabel({ position = above, text = "Pile of crates", textSize = 26 })
local board = UI.screen({
    position = above - vector.create(0, 0.35, 0),
    width = 160,
    height = 16,
    billboard = true,
    constantSize = true,
    box = "none",
})
UI.bar({ parent = board, value = 70, max = 100, width = 160, height = 16 })
