--!strict

-- A crate as a bench with two seats, facing its +Z, and two people sitting on it.
local HIPS_ABOVE_TOP = 0.1
local SEAT_FORWARD = 0.35

local bench = Entities.spawn("crate_large", vector.create(0, 0.525, -3.5), { frozen = true })
local top = bench.bounds.center.y + bench.bounds.size.y / 2
local floor = bench.bounds.center.y - bench.bounds.size.y / 2
bench.seats = {
    { position = vector.create(-0.3, top + HIPS_ABOVE_TOP, SEAT_FORWARD), exits = { vector.create(-0.3, floor, 0.9) } },
    { position = vector.create(0.3, top + HIPS_ABOVE_TOP, SEAT_FORWARD), exits = { vector.create(0.3, floor, 0.9) } },
}

for seat = 1, 2 do
    local sitter = Characters.spawn(vector.create(seat - 1.5, 0, -2), { name = `Sitter {seat}` })
    sitter:sit(bench, seat)
end
