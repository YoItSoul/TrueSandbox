--!strict

-- ============================================================
-- The tool gun: Precision on your screen
-- ============================================================
-- While Precision holds an object, this draws a box around it and
-- turns your key presses into moves the server makes
-- (server/modules/precision.luau):
--
--   Arrows             move forward, back, left, right
--   Page Up / Down     move up, down
--   Shift + arrows     turn left/right (around up) and tip
--                      forward/back (around your side)
--   Shift + Page Up/Dn roll (around the way you face)
--   Home               square it up
--
-- Those are the starting keys of named actions, so players can
-- change them in the settings window. "Forward" is the world
-- direction closest to where you look, so every move lands exactly
-- on the grid.
-- ============================================================

local Shared = require("../../shared/tools")
local ToolGunFrames = require("./tool_gun_frames")

local BOX_COLOR = { r = 1, g = 0.75, b = 0.2, a = 1 }
local BOX_PADDING = 0.04 -- meters, so the box shows outside the object
local UP = vector.create(0, 1, 0)

local turning = Input.action("precision_turn", { keys = { "Shift" }, title = "Precision: hold to turn instead of move", category = "Tool gun" })

local function pickedObject(): Entity?
    if not LocalPlayer:isValid() then
        return nil
    end
    return LocalPlayer:getEntity("toolPicked")
end

-- ============================================================
-- 1. Which way is forward
-- ============================================================
-- The flat part of where you look, snapped to the nearest of the
-- four world directions along the ground.

local function forwardAxis(): vector
    local look = LocalPlayer.lookDirection
    if math.abs(look.x) > math.abs(look.z) then
        return vector.create(math.sign(look.x), 0, 0)
    end
    return vector.create(0, 0, if look.z < 0 then -1 else 1)
end

local function rightAxis(): vector
    return vector.cross(forwardAxis(), UP)
end

-- ============================================================
-- 2. Keys to moves
-- ============================================================
-- Each nudge is an action with a starting key. Pressed on its own
-- it moves the object; with "precision_turn" held it turns it.

type Nudge = { name: string, key: KeyName, label: string }

local NUDGES: { Nudge } = {
    { name = "forward", key = "Up", label = "forward" },
    { name = "back", key = "Down", label = "back" },
    { name = "left", key = "Left", label = "left" },
    { name = "right", key = "Right", label = "right" },
    { name = "up", key = "PageUp", label = "up" },
    { name = "down", key = "PageDown", label = "down" },
}

local function moveFor(nudge: string): vector
    local forward, right = forwardAxis(), rightAxis()
    local moves: { [string]: vector } = {
        forward = forward,
        back = -forward,
        right = right,
        left = -right,
        up = UP,
        down = -UP,
    }
    return moves[nudge]
end

local function turnFor(nudge: string): vector
    local forward, right = forwardAxis(), rightAxis()
    local turns: { [string]: vector } = {
        left = UP,
        right = -UP,
        forward = -right,
        back = right,
        up = forward,
        down = -forward,
    }
    return turns[nudge]
end

local function onNudge(nudge: string)
    local isTurning = turning:isDown()
    local direction = if isTurning then turnFor(nudge) else moveFor(nudge)
    Net.send(Shared.PrecisionAct, { action = if isTurning then "turn" else "move", direction = direction })
end

-- ============================================================
-- 3. The box
-- ============================================================
-- Its eight corners in its own space (from `bounds`), turned into
-- world points with `toWorld`, joined by twelve lines.

local EDGES = { { 1, 2 }, { 2, 4 }, { 4, 3 }, { 3, 1 }, { 5, 6 }, { 6, 8 }, { 8, 7 }, { 7, 5 }, { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 } }

local function drawBox(object: Entity)
    local bounds = object.bounds
    local half = bounds.size / 2 + vector.one * BOX_PADDING
    local corners = {}
    for _, signs in { { -1, -1, -1 }, { 1, -1, -1 }, { -1, 1, -1 }, { 1, 1, -1 }, { -1, -1, 1 }, { 1, -1, 1 }, { -1, 1, 1 }, { 1, 1, 1 } } do
        local corner = bounds.center + vector.create(half.x * signs[1], half.y * signs[2], half.z * signs[3])
        table.insert(corners, object:toWorld(corner))
    end
    for _, edge in EDGES do
        Lines.draw(corners[edge[1]], corners[edge[2]], { width = 0.02, color = BOX_COLOR })
    end
end

-- ============================================================
-- 4. Hooking it up
-- ============================================================
-- `isActive` comes from client/tools.luau: true while the tool gun
-- is out with Precision picked.

local function start(isActive: () -> boolean)
    local function whenHolding(act: () -> ())
        return function()
            if isActive() and pickedObject() then
                act()
            end
        end
    end
    for _, nudge in NUDGES do
        local action = Input.action(`precision_{nudge.name}`, { keys = { nudge.key }, title = `Precision: move {nudge.label}`, category = "Tool gun" })
        action.pressed:connect(whenHolding(function()
            onNudge(nudge.name)
        end))
    end
    local square = Input.action("precision_square", { keys = { "Home" }, title = "Precision: square it up", category = "Tool gun" })
    square.pressed:connect(whenHolding(function()
        Net.send(Shared.PrecisionAct, { action = "square", direction = UP })
    end))
    local function everyFrame()
        local object = pickedObject()
        if object and isActive() then
            drawBox(object)
        end
    end
    ToolGunFrames.whileOut(function()
        return Events.Update:connect(everyFrame)
    end)
end

return table.freeze({ start = start })
