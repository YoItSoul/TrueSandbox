--!strict

-- Three beams across the front of the wall: lightning, a red laser, and a rope that sags.
local RED = Color.new(1, 0.2, 0.2)
local HEMP = Color.new(0.55, 0.42, 0.28)
local left = vector.create(2.2, 2.4, -9.7)
local right = vector.create(5.8, 2.4, -9.7)
local step = vector.create(0, 0.7, 0)

Effects.beam(left, right, { duration = 60 })
Effects.beam(left - step, right - step, { style = "laser", color = RED, duration = 60 })
Effects.beam(left - step * 2, right - step * 2, {
    style = "rope",
    sag = 0.4,
    width = 0.04,
    color = HEMP,
    duration = 60,
})
