--!strict

-- ============================================================
-- The use prompt
-- ============================================================
-- Look at something you can use, like a door or a vehicle, and four
-- corners close round the crosshair. That's all: no words and no key.
-- Players learn the use key once (the settings window shows it), and
-- after that the corners are enough to say "this does something".
--
-- The game decides what you'd use (Use.target), the same way the
-- server does when you press it, so the corners only show when
-- pressing use would do something. Things still say what using them
-- does with entity.useText, like "Open" or "Get in", for a mod that
-- wants to word its own prompt.
--
-- The corners belong to the crosshair, so they hide with it: while
-- you aim down your sights, sit in a seat, or have the pointer free
-- for a menu.
-- ============================================================

local SIZE = 44 -- the square the corners mark out, round the middle
local ARM = 9 -- how long each side of a corner is
local THICK = 2

-- White, with a dark copy one pixel down and right, like the
-- crosshair's, so the corners read over a bright sky or a dark room.
local WHITE = Color.new(1, 1, 1, 0.9)
local SHADOW = Color.new(0, 0, 0, 0.6)

-- Each corner: where it is, and which way its two arms go.
local CORNERS = {
    { x = 0, y = 0, across = 1, down = 1 },
    { x = SIZE, y = 0, across = -1, down = 1 },
    { x = 0, y = SIZE, across = 1, down = -1 },
    { x = SIZE, y = SIZE, across = -1, down = -1 },
}

local function drawCorners(paint: Painter, nudge: number, color: Color)
    for _, corner in CORNERS do
        local left = if corner.across > 0 then corner.x else corner.x - ARM
        local top = if corner.down > 0 then corner.y else corner.y - THICK
        paint:rect({ x = left + nudge, y = top + nudge, width = ARM, height = THICK, color = color })
        left = if corner.across > 0 then corner.x else corner.x - THICK
        top = if corner.down > 0 then corner.y else corner.y - ARM
        paint:rect({ x = left + nudge, y = top + nudge, width = THICK, height = ARM, color = color })
    end
end

-- One pixel wider and taller than the square, for the shadow.
local corners = UI.canvas({
    anchor = "center",
    width = SIZE + 1,
    height = SIZE + 1,
    visible = false,
    draw = function(paint)
        drawCorners(paint, 1, SHADOW)
        drawCorners(paint, 0, WHITE)
    end,
})

local aim = Input.action("aim")

Events.Update:connect(function()
    local isLooking = LocalPlayer.isAlive and LocalPlayer.seat == nil and not aim:isDown() and not Input.isMouseFree()
    corners.visible = isLooking and Use.targetOf(LocalPlayer) ~= nil
end)
