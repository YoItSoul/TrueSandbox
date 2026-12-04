--!strict

-- A wall of frozen crates, the route Navigation finds around it, drawn
-- on the ground, and a robot walking it.
local FROM = vector.create(-5, 0, 0)
local TO = vector.create(5, 0, 0)
local CRATE = 1.05

for step = -2, 4 do
    Entities.spawn("crate_large", vector.create(0, CRATE / 2, step * CRATE), { frozen = true })
end

local route = Navigation.path(FROM, TO)
if route then
    local last = FROM
    for _, point in route do
        local leg = point - last
        if vector.magnitude(leg) > 0.1 then
            Decals.add({
                shape = "line",
                position = last,
                width = 0.25,
                length = vector.magnitude(leg),
                facing = math.deg(math.atan2(-leg.x, -leg.z)),
                color = Color.new(0.2, 0.7, 1),
            })
        end
        last = point
    end
end

local walker = Characters.spawn(FROM, { name = "Walker", model = "bodies:robot" })
walker:moveTo(TO)
