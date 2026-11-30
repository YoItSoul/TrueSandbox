--!strict

local SHADE = Color.new(0, 0, 0, 0.6)
local GREY = Color.new(0.7, 0.75, 0.8)
local ammo = 30

local counter = UI.canvas({
    anchor = "bottom_right",
    offset = { x = -24, y = -24 },
    width = 180,
    height = 64,
    draw = function(paint, width, height)
        paint:rect({ width = width, height = height, color = SHADE, corners = 12 })
        paint:text({ text = tostring(ammo), x = 16, y = 10, textSize = 36, outline = 2 })
        paint:text({ text = "rounds", x = 90, y = 24, textSize = 16, color = GREY })
    end,
})

-- Something changed: paint it again.
ammo -= 1
counter:redraw()
