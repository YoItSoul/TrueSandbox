--!strict

-- The echo after a rifle shot, measured with Sounds.loudness, drawn
-- as a row of bars on the ground: one bar for each thirtieth of a
-- second, left to right as the camera sees it, taller the louder the
-- sound is then. Heights go by the square root of the level, so the
-- quiet end shows as well as the loud start.
local STEP = 1 / 30
local MIDDLE = vector.create(0, 0, -4)
local WIDTH = 5 -- meters for the whole sound
local HEIGHT = 2 -- meters for the loudest step

local levels = Sounds.loudness("rifle_basic_tail", STEP)
local loudest = 0
for _, level in levels do
    loudest = math.max(loudest, level)
end
local spacing = WIDTH / math.max(#levels, 1)
-- The camera looks down +z, so +x is on the picture's left: time runs toward -x.
local start = MIDDLE + vector.create(WIDTH / 2, 0, 0)

Events.Update:connect(function()
    for index, level in levels do
        local share = if loudest > 0 then math.sqrt(level / loudest) else 0
        local foot = start - vector.create((index - 0.5) * spacing, -0.03, 0)
        local color = Color.new(0.3 + share * 0.7, 0.8 - share * 0.4, 0.3)
        Lines.draw(foot, foot + vector.create(0, math.max(share * HEIGHT, 0.03), 0), { color = color, width = spacing * 0.7 })
    end
    Lines.draw(start + vector.create(0, 0.04, 0), start - vector.create(WIDTH, -0.04, 0), { color = Color.new(0.15, 0.15, 0.15), width = 0.03 })
end)
