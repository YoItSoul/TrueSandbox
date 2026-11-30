--!strict

-- Two rows of 400 lamps down a street. Each screen lights the nearest ones for real
-- and draws the rest as glows, so you can put down as many as the street needs.
local LAMPS_EACH_SIDE = 400
local SPACING = 6
local WARM = Color.new(1, 0.72, 0.4)

for index = 1, LAMPS_EACH_SIDE do
    for _, side in { -4, 4 } do
        local lamp = Lights.point({ color = WARM, range = 7, brightness = 2, shadows = false, flicker = 0.15 })
        lamp.position = vector.create(side, 3, index * SPACING)
    end
end
