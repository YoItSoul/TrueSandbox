--!strict

-- A flame above the middle of the bottom of the screen while you're burning.
local BURNING = "burning_icon:burning"
local ORANGE = Color.new(1, 0.45, 0.1)
local YELLOW = Color.new(1, 0.85, 0.3)

local burningIcon = UI.canvas({
    anchor = "bottom_center",
    offset = { x = 0, y = -96 },
    width = 48,
    height = 64,
    visible = false,
    draw = function(paint, width, height)
        local middle = width / 2
        paint:shape({ points = { { x = middle, y = 0 }, { x = width - 4, y = 40 }, { x = 4, y = 40 } }, color = ORANGE })
        paint:circle({ x = middle, y = height - 22, radius = 20, color = ORANGE })
        paint:circle({ x = middle, y = height - 16, radius = 10, color = YELLOW })
    end,
})

Events.StatusAdded:connect(function(target, status)
    if target.id == LocalPlayer.id and status.name == BURNING then
        burningIcon.visible = true
    end
end)

Events.StatusRemoved:connect(function(target, status)
    if target.id == LocalPlayer.id and status.name == BURNING then
        burningIcon.visible = false
    end
end)

-- Already burning when this mod loads, like after a reload.
if LocalPlayer:isValid() then
    burningIcon.visible = Status.get(LocalPlayer, BURNING) ~= nil
end
