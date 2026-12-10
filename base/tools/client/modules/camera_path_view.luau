--!strict

-- ============================================================
-- The tool gun: your camera path on your screen
-- ============================================================
-- Your path is a value only you can see, "cameraPath", six numbers a
-- point (server/modules/camera_paths.luau). While Camera path is out,
-- each point shows as a small camera marker looking the way it
-- looked, with the curve the camera will fly drawn through them.
--
-- A right click plays it: a camera rig (Cameras.rig) flies along the
-- curve at the speed on the tool card, every frame, so it's smooth at
-- any frame rate. The curve is a Catmull-Rom spline, which passes
-- through every point and bends gently between them, and the camera
-- keeps the same speed all the way by going by distance along it,
-- not by point. It looks:
--
--   Along the path       the way it's flying
--   What you aim at      at the thing under your crosshair when you
--                        right clicked (along the path if nothing)
--   As each point looked turning smoothly from each point's look to
--                        the next
--
-- A right click while it plays stops it, and it stops by itself at
-- the end. Only your view moves: your body stays where it is.
--
-- In a replay, a path played while recording plays again at the
-- same moment, and a right click plays the recorded path whenever
-- you like, whatever you hold.
-- ============================================================

local Shared = require("../../shared/tools")
local ToolGunFrames = require("./tool_gun_frames")
local Values = require("./tool_values")

local TOOL = "Camera path"
local SAMPLES_PER_SPAN = 16
local MARKER_SIZE = 0.18 -- meters
local LOOK_LENGTH = 0.35 -- meters
local NEAREST_MARKER = 0.5 -- meters from your eyes; closer ones aren't drawn
local LOOK_AHEAD = 2 -- meters along the path, for "Along the path"
local POINT_LINE: LineOptions = { width = 0.035, color = { r = 1, g = 0.85, b = 0.2, a = 1 } }
local PATH_LINE: LineOptions = { width = 0.03, color = { r = 1, g = 0.42, b = 0.1, a = 1 } }
local UP = vector.create(0, 1, 0)

type Point = { position: vector, look: vector }
type Sample = { position: vector, look: vector, distance: number }

local rig: CameraRig? = nil
local samples: { Sample } = {}
local travelled = 0
local target: Entity? = nil

-- ============================================================
-- 1. The path and its curve
-- ============================================================

local function pathNow(): { Point }
    local numbers = LocalPlayer:getValue("cameraPath", {} :: { JsonValue }) :: any
    local path: { Point } = {}
    if type(numbers) ~= "table" then
        return path
    end
    for start = 1, #numbers - 5, 6 do
        table.insert(path, {
            position = vector.create(numbers[start], numbers[start + 1], numbers[start + 2]),
            look = vector.create(numbers[start + 3], numbers[start + 4], numbers[start + 5]),
        })
    end
    return path
end

-- Catmull-Rom between b and c, with a and d the points either side.
local function spline(a: vector, b: vector, c: vector, d: vector, t: number): vector
    local t2, t3 = t * t, t * t * t
    return 0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (3 * b - a - 3 * c + d) * t3)
end

-- Points along the whole curve, each with how far along it is. The
-- ends count twice, so the curve starts and stops on them.
local function sampled(path: { Point }): { Sample }
    local list: { Sample } = {}
    if #path == 0 then
        return list
    end
    table.insert(list, { position = path[1].position, look = path[1].look, distance = 0 })
    for index = 1, #path - 1 do
        local a, b = path[math.max(index - 1, 1)], path[index]
        local c, d = path[index + 1], path[math.min(index + 2, #path)]
        for step = 1, SAMPLES_PER_SPAN do
            local t = step / SAMPLES_PER_SPAN
            local position = spline(a.position, b.position, c.position, d.position, t)
            local look = vector.normalize(spline(a.look, b.look, c.look, d.look, t))
            local last = list[#list]
            table.insert(list, { position = position, look = look, distance = last.distance + vector.magnitude(position - last.position) })
        end
    end
    return list
end

-- Where the curve is at a distance along it, and which way the points
-- there looked.
local function at(distance: number): (vector, vector)
    for index = 2, #samples do
        local before, after = samples[index - 1], samples[index]
        if after.distance >= distance then
            local span = math.max(after.distance - before.distance, 0.0001)
            local t = (distance - before.distance) / span
            return vector.lerp(before.position, after.position, t), vector.lerp(before.look, after.look, t)
        end
    end
    local last = samples[#samples]
    return last.position, last.look
end

-- ============================================================
-- 2. Playing it
-- ============================================================

-- The camera moves each frame only while the path plays.
local playListener: Connection? = nil

local function stop()
    local playing = rig
    rig = nil
    if playing and playing:isValid() then
        playing:destroy()
    end
    if playListener then
        playListener:disconnect()
        playListener = nil
    end
end

local function lookAtFor(position: vector, pointLook: vector): vector
    local looks = Values.get(TOOL, "looks") or 1
    local thing = target
    if looks == 2 and thing and thing:isValid() then
        return thing.position
    elseif looks == 3 then
        return position + pointLook
    end
    local ahead = at(travelled + LOOK_AHEAD)
    if vector.magnitude(ahead - position) < 0.01 then
        return position + pointLook
    end
    return ahead
end

local function advance(seconds: number)
    local playing = rig
    if not playing or not playing:isValid() then
        stop()
        return
    end
    travelled += (Values.get(TOOL, "speed") or 3) * seconds
    local length = samples[#samples].distance
    local position, look = at(math.min(travelled, length))
    playing.position = position
    playing.lookAt = lookAtFor(position, look)
    if travelled >= length then
        stop()
    end
end

local function play(thing: Entity?)
    if rig then
        stop()
        return
    end
    samples = sampled(pathNow())
    if #samples < 2 then
        return
    end
    travelled = 0
    target = thing
    local position, look = at(0)
    rig = Cameras.rig({ layer = "tool", position = position, lookAt = position + look, smoothSeconds = 0 })
    advance(0)
    if rig and not playListener then
        playListener = Events.Update:connect(advance)
    end
end

-- ============================================================
-- 3. The markers
-- ============================================================

local function drawMarker(point: Point)
    local look = vector.normalize(point.look)
    local side = vector.cross(look, UP)
    side = if vector.magnitude(side) < 0.01 then vector.create(1, 0, 0) else vector.normalize(side)
    local up = vector.cross(side, look)
    local half = MARKER_SIZE / 2
    local corners = {
        point.position + (side + up) * half,
        point.position + (side - up) * half,
        point.position + (-side - up) * half,
        point.position + (-side + up) * half,
    }
    for index, corner in corners do
        Lines.draw(corner, corners[index % 4 + 1], POINT_LINE)
    end
    Lines.draw(point.position, point.position + look * LOOK_LENGTH, POINT_LINE)
end

local function drawPath()
    -- A point you've just laid sits at your eyes, and drawn there it
    -- would fill the screen: what's that close isn't drawn.
    local function isFar(position: vector): boolean
        return vector.magnitude(position - LocalPlayer.eyePosition) > NEAREST_MARKER
    end
    local path = pathNow()
    for _, point in path do
        if isFar(point.position) then
            drawMarker(point)
        end
    end
    local curve = sampled(path)
    for index = 2, #curve do
        local from, to = curve[index - 1].position, curve[index].position
        if isFar(from) and isFar(to) then
            Lines.draw(from, to, PATH_LINE)
        end
    end
end

-- `isOut` comes from client/tools.luau: true while the tool gun is
-- out with Camera path picked.
local function start(isOut: () -> boolean)
    Net.listen(Shared.CameraPathPlay, function(request)
        play(request.target)
    end)
    if Session.isReplay() then
        local options: InputActionOptions = {
            keys = { "MouseRight" },
            title = "Camera path: play it in a replay",
            category = "Replays",
        }
        Input.action("camera_path_replay", options).pressed:connect(function()
            play(nil)
        end)
    end
    -- The path is drawn while the tool gun is out (tool_gun_frames).
    local function everyFrame()
        if isOut() and not rig then
            drawPath()
        end
    end
    ToolGunFrames.whileOut(function()
        return Events.Update:connect(everyFrame)
    end)
end

-- What a preset keeps of the path, and loading one back.
local function saved(): { number }
    local numbers = LocalPlayer:getValue("cameraPath", {} :: { JsonValue }) :: any
    return if type(numbers) == "table" then table.clone(numbers) else {}
end

local function load(value: any)
    if type(value) ~= "table" then
        return
    end
    local points: { number } = {}
    for _, number in value do
        if type(number) ~= "number" then
            return
        end
        table.insert(points, number)
    end
    Net.send(Shared.CameraPathLoad, { points = points })
end

return table.freeze({ start = start, saved = saved, load = load, isPlaying = function(): boolean
    return rig ~= nil
end })
