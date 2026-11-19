--!strict

-- A safe zone in front of the pile of crates, shared with every player's game.
Zones.add({
    position = vector.create(0, 1.55, -2),
    size = vector.create(4, 3, 3),
    tags = { "safe" },
    visibleTo = "everyone",
})
