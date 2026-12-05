--!strict

-- ============================================================
-- The tool gun: Camera path
-- ============================================================
-- A path for a camera to fly along, for a shot that moves:
--
--   Left click     -> a point where your eyes are, looking where you
--                     look. Each one goes on your undo list, so undo
--                     takes back the last point.
--   Right click    -> play the path on your screen, or stop it. With
--                     "Looks at" set to "What you aim at", the camera
--                     looks at what's under your crosshair as you
--                     right click.
--
-- Only you see your path and its markers, and playing it moves only
-- your own view (client/modules/camera_path_view.luau), so the path
-- lives in a value only you can see, "cameraPath": six numbers a
-- point, where it is and which way it looks. Saving a preset in the
-- tool menu keeps the path too, and loading one sends it back here,
-- checked like a click.
--
-- Another server mod can give a player a path, like a cinematic that
-- sets up a shot, with
--
--   Messages.post("tools:camera_path", { matchId = player.matchId, points = { x, y, z, lookX, lookY, lookZ, ... } })
--
-- the same six numbers a point, near the player. It goes on their
-- undo list like a loaded preset.
-- ============================================================

local Shared = require("../../shared/tools")

local MOST_POINTS = 64
local MOST_FROM_EYES = 500 -- meters a loaded point may be from you
local PICK_REACH = 300 -- meters, for the thing to look at

type Point = { position: vector, look: vector }

local paths: { [ServerPlayer]: { Point } } = {}

local function pathOf(player: ServerPlayer): { Point }
    local path = paths[player]
    if not path then
        path = {}
        paths[player] = path
    end
    return path
end

local function share(player: ServerPlayer)
    local numbers = {}
    for _, point in pathOf(player) do
        local position, look = point.position, point.look
        for _, number in { position.x, position.y, position.z, look.x, look.y, look.z } do
            table.insert(numbers, number)
        end
    end
    player:setValue("cameraPath", numbers, { visibleTo = "owner" })
end

-- Undo puts the path back as it was before the change.
local function changePath(player: ServerPlayer, text: string, path: { Point })
    local before = table.clone(pathOf(player))
    paths[player] = path
    share(player)
    Undo.add(player, {
        text = text,
        undo = function()
            if player:isValid() then
                paths[player] = before
                share(player)
            end
        end,
    })
end

-- A left click: a point at your eyes. Says it did something, so the
-- tool gun waits a moment before the next.
local function use(player: ServerPlayer, _reach: number): boolean
    local path = table.clone(pathOf(player))
    if #path >= MOST_POINTS then
        Messages.post("chat:tell", { matchId = player.matchId, text = `A path has at most {MOST_POINTS} points.` })
        return false
    end
    table.insert(path, { position = player.eyePosition, look = player.lookDirection })
    changePath(player, "Path point", path)
    return true
end

local function letGo(_player: ServerPlayer) end

-- A right click: play it, or stop it, on your screen.
local function play(player: ServerPlayer)
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = PICK_REACH, ignore = { player } })
    Net.sendTo(Shared.CameraPathPlay, player, { target = if hit then hit.entity else nil })
end

-- A path from one of your presets. Each point has to be a real place
-- near you and a real direction, as a click would make.
local function pointsFrom(player: ServerPlayer, numbers: { number }): { Point }?
    if #numbers % 6 ~= 0 or #numbers > MOST_POINTS * 6 then
        return nil
    end
    local path: { Point } = {}
    for start = 1, #numbers, 6 do
        local position = vector.create(numbers[start], numbers[start + 1], numbers[start + 2])
        local look = vector.create(numbers[start + 3], numbers[start + 4], numbers[start + 5])
        local isNear = vector.magnitude(position - player.eyePosition) <= MOST_FROM_EYES
        if not isNear or vector.magnitude(look) < 0.5 then
            return nil
        end
        table.insert(path, { position = position, look = vector.normalize(look) })
    end
    return path
end

Net.listen(Shared.CameraPathLoad, function(player, loaded)
    local path = pointsFrom(player, loaded.points)
    if path then
        changePath(player, "Load path", path)
    end
end)

Messages.listen("tools:camera_path", function(data: any)
    local player = if type(data) == "table" and type(data.matchId) == "string" then Players.get(data.matchId) else nil
    local numbers = if type(data) == "table" then data.points else nil
    if not player or type(numbers) ~= "table" then
        return
    end
    for _, number in numbers do
        if type(number) ~= "number" or number ~= number then
            return
        end
    end
    local path = pointsFrom(player, numbers)
    if path then
        changePath(player, "Load path", path)
    end
end)

Events.PlayerLeft:connect(function(player)
    paths[player] = nil
end)

return table.freeze({
    use = use,
    letGo = letGo,
    play = play,
})
