--!strict

-- A crate as a bench with two seats. Use (E) on it sits you in the free seat nearest you, and use
-- again stands you up at that seat's exit, in front of the bench. A character already rests on
-- the other seat, and the bench says whenever someone sits down or gets up.

local BENCH_AT = vector.create(0, 0.5, -5)
local HIPS_ABOVE_SEAT = 0.1
local SEAT_FORWARD = 0.35

Entities.spawn("building_blocks:plate_4x4m", vector.create(0, -0.05, -5), { frozen = true })
local bench = Entities.spawn("crates:crate_large", BENCH_AT, { frozen = true })
bench.usable = true
bench.useText = "Sit"

-- Seats are in the bench's own space: a seat's position is where the sitter's middle goes, a
-- little above the top and toward the front edge so their legs hang over it, facing its +Z
-- (toward spawn). Each exit is where their feet go when they get up: on the floor in front.
local top = bench.bounds.center.y + bench.bounds.size.y / 2
local floor = bench.bounds.center.y - bench.bounds.size.y / 2
bench.seats = {
    { position = vector.create(0.3, top + HIPS_ABOVE_SEAT, SEAT_FORWARD), exits = { vector.create(0.3, floor, 0.9) }, usable = true },
    { position = vector.create(-0.3, top + HIPS_ABOVE_SEAT, SEAT_FORWARD), exits = { vector.create(-0.3, floor, 0.9) }, usable = true },
}

bench.seatTaken:connect(function(person, seat)
    Log.info(`{person.name} sat on seat {seat}`)
end)
bench.seatFreed:connect(function(person, seat)
    Log.info(`{person.name} got up from seat {seat}`)
end)

local resting = Characters.spawn(BENCH_AT + vector.create(-0.3, 1, 1), { name = "Resting" })
resting:sit(bench, 2)
