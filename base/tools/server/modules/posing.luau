--!strict

-- ============================================================
-- The tool gun: Pose
-- ============================================================
-- Poses a ragdoll bone by bone:
--
--   Left click a ragdoll   -> pick the bone you aim at. The whole
--                             body holds still (frozen) while you
--                             pose it. Click another bone to pick
--                             that one.
--   Arrows                 -> turn the bone one angle step: left
--                             and right around up, forward and
--                             back around your side
--   Page Up / Page Down    -> turn it around the way you look
--   Middle mouse, held     -> turn it with the mouse
--   Shift + arrows, Page   -> move the whole body one grid step
--   Alt + arrows, Page     -> move a picked hand or foot one grid
--                             step; its arm or leg bends to reach
--                             (entity:reachLimb)
--   Alt + middle mouse     -> drag the hand or foot with the mouse
--   Alt + Home / Alt + End -> draw the bone a tenth bigger, or smaller
--                             (entity:setBoneScales: only its look)
--   End                    -> freeze or free the bone
--   Shift + End            -> freeze or free the whole body
--   M                      -> mirror the pose, left for right
--   Home                   -> back to the model's own pose
--   P                      -> your poses: put on a built-in or a
--                             saved one, or save this one
--   Right click            -> let go. The pose stays.
--
-- The bones below the one you turn go with it, the way a hand
-- goes with its arm. Every change goes on your undo list, so Z
-- takes it back (server/modules/pose_undo.luau).
--
-- Your game (client/modules/pose_view.luau) turns keys into
-- requests; this file checks each one and makes it, so you only
-- ever pose what you may change.
-- ============================================================

local Shared = require("../../shared/tools")
local Presets = require("../../shared/pose_presets")
local PlayerSettings = require("./player_settings")
local PoseUndo = require("./pose_undo")

-- ============================================================
-- 1. Settings and who holds what
-- ============================================================

local SMALLEST_GRID, LARGEST_GRID = 0.01, 4 -- meters
local SMALLEST_ANGLE, LARGEST_ANGLE = 1, 90 -- degrees
-- The mouse sends many small turns while you drag, never a big one.
local MOST_DRAG = 30 -- degrees
local MOST_REACH_DRAG = 0.5 -- meters a reach drag moves in one send
local SCALE_STEP = 0.1
local SMALLEST_SCALE, LARGEST_SCALE = 0.1, 5
local MOST_TIP = 180 -- degrees
local MOST_NAME = 40 -- letters of a pose's name on the undo list
local undoable = PoseUndo.undoable

type Settings = { angle: number, grid: number }
type Held = { ragdoll: ServerEntity, bone: string, isDragging: boolean }

local playerSettings = PlayerSettings.new(function(): Settings
    return { angle = 15, grid = 0.25 }
end)
local settingsOf = playerSettings.of
local heldByPlayer: { [string]: Held } = {}

-- Your game marks the bone you picked, so it needs to know which
-- ragdoll and bone that is. Only you can see these values.
local function share(player: ServerPlayer)
    local held = heldByPlayer[player.matchId]
    player:setValue("toolPicked", if held then held.ragdoll else nil, { visibleTo = "owner" })
    player:setValue("toolPickedBone", if held then held.bone else nil, { visibleTo = "owner" })
end

-- ============================================================
-- 2. Picking a bone, and letting go
-- ============================================================
-- Picking a ragdoll freezes it, so it holds the pose you give it
-- (that's a step you can undo too). Letting go leaves it as it is.

local function letGo(player: ServerPlayer)
    if heldByPlayer[player.matchId] then
        heldByPlayer[player.matchId] = nil
        share(player)
    end
end

local function use(player: ServerPlayer, reach: number): boolean
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, {
        range = reach,
        ignore = { player },
    })
    local ragdoll = if hit then hit.entity else nil
    if not (hit and ragdoll and ragdoll.isRagdoll and ragdoll:allows(player)) then
        return false
    end
    local held = heldByPlayer[player.matchId]
    if not ragdoll.frozen and not (held and held.ragdoll.id == ragdoll.id) then
        undoable(player, ragdoll, "hold still", function()
            ragdoll.frozen = true
        end)
    end
    local bone = hit.bone or ragdoll.bones[1].name
    heldByPlayer[player.matchId] = { ragdoll = ragdoll, bone = bone, isDragging = false }
    share(player)
    return true
end

-- ============================================================
-- 3. Turning, moving, freezing, mirroring, resetting
-- ============================================================

-- A move goes along one world axis, like (0, 0, -1), as Precision's
-- do. A turn can go around any way: only its length must be 1.
local function isAxis(direction: vector): boolean
    local parts = { direction.x, direction.y, direction.z }
    local count = 0
    for _, part in parts do
        if part ~= 0 and math.abs(part) ~= 1 then
            return false
        end
        count += math.abs(part)
    end
    return count == 1
end

local function isTurnAxis(axis: vector): boolean
    return math.abs(vector.magnitude(axis) - 1) < 0.01
end

-- A drag is one step on the undo list however long it lasts: the
-- first turn of a drag notes the pose, the rest just turn.
local function turnBone(
    player: ServerPlayer,
    held: Held,
    axis: vector,
    degrees: number,
    isDrag: boolean
)
    local bone = held.ragdoll:getBone(held.bone)
    if not (bone and isTurnAxis(axis)) then
        return
    end
    if isDrag and held.isDragging then
        bone:turn(axis, degrees)
        return
    end
    held.isDragging = isDrag
    undoable(player, held.ragdoll, `turn {held.bone}`, function()
        bone:turn(axis, degrees)
    end)
end

local function toggleBone(player: ServerPlayer, held: Held)
    local bone = held.ragdoll:getBone(held.bone)
    if bone then
        local verb = if bone.frozen then "free" else "freeze"
        undoable(player, held.ragdoll, `{verb} {held.bone}`, function()
            bone.frozen = not bone.frozen
        end)
    end
end

local function toggleBody(player: ServerPlayer, held: Held)
    local ragdoll = held.ragdoll
    undoable(player, ragdoll, if ragdoll.frozen then "free" else "freeze", function()
        ragdoll.frozen = not ragdoll.frozen
    end)
end

-- Moving a hand or foot to a point, its limb bending to reach. A drag,
-- like a turning drag, is one step on the undo list. A bone without
-- two physics bones above it can't reach: you hear why once.
local function reachTo(player: ServerPlayer, held: Held, offset: vector, isDrag: boolean)
    local ragdoll = held.ragdoll
    local bone = ragdoll:getBone(held.bone)
    local parent = if bone then bone.parent else nil
    if not (bone and parent and parent.parent) then
        if not isDrag or not held.isDragging then
            Messages.post("chat:tell", { matchId = player.matchId, text = "Pick a hand or foot to reach with: a bone with an arm or leg above it." })
        end
        held.isDragging = isDrag
        return
    end
    local target = bone.position + offset
    local holding: ReachLimbOptions = { frozen = true }
    if isDrag and held.isDragging then
        pcall(ragdoll.reachLimb, ragdoll, held.bone, target, holding)
        return
    end
    held.isDragging = isDrag
    undoable(player, ragdoll, `reach with {held.bone}`, function()
        ragdoll:reachLimb(held.bone, target, holding)
    end)
end

type Request = { action: string, axis: vector, degrees: number }

local ACTIONS: { [string]: (ServerPlayer, Held, Request) -> () } = {
    turn = function(player, held, request)
        turnBone(player, held, request.axis, settingsOf(player).angle, false)
    end,
    drag = function(player, held, request)
        local degrees = math.clamp(request.degrees, -MOST_DRAG, MOST_DRAG)
        turnBone(player, held, request.axis, degrees, true)
    end,
    dragEnd = function(_, held)
        held.isDragging = false
    end,
    move = function(player, held, request)
        if isAxis(request.axis) then
            undoable(player, held.ragdoll, "move", function()
                held.ragdoll.position += request.axis * settingsOf(player).grid
            end)
        end
    end,
    reach = function(player, held, request)
        if isAxis(request.axis) then
            reachTo(player, held, request.axis * settingsOf(player).grid, false)
        end
    end,
    reachDrag = function(player, held, request)
        local offset = request.axis * request.degrees
        if vector.magnitude(offset) <= MOST_REACH_DRAG and isTurnAxis(request.axis) then
            reachTo(player, held, offset, true)
        end
    end,
    scale = function(player, held, request)
        local ragdoll, name = held.ragdoll, held.bone
        local now = ragdoll:getBoneScales()[name] or 1
        local scale = math.clamp(math.round((now + math.sign(request.degrees) * SCALE_STEP) * 10) / 10, SMALLEST_SCALE, LARGEST_SCALE)
        if scale ~= now then
            undoable(player, ragdoll, `scale {name}`, function()
                ragdoll:setBoneScales({ [name] = scale })
            end)
        end
    end,
    freeze = toggleBone,
    freezeBody = toggleBody,
    mirror = function(player, held)
        local ragdoll = held.ragdoll
        undoable(player, ragdoll, "mirror", function()
            ragdoll:setPose(ragdoll:getPose() or {}, { mirrored = true })
        end)
    end,
    reset = function(player, held)
        local ragdoll = held.ragdoll
        undoable(player, ragdoll, "reset", function()
            ragdoll:setPose(ragdoll:restPose() or {})
        end)
    end,
}

-- The ragdoll must still be there, and still yours to change
-- (someone may have taken it away from you since you picked it).
local function heldFor(player: ServerPlayer): Held?
    local held = heldByPlayer[player.matchId]
    if held and not (held.ragdoll:isValid() and held.ragdoll:allows(player)) then
        letGo(player)
        return nil
    end
    return held
end

Net.listen(Shared.PoseAct, function(player, request)
    local held = heldFor(player)
    local doThis = ACTIONS[request.action]
    if held and doThis then
        held.isDragging = held.isDragging and request.action == "drag"
        doThis(player, held, request)
    end
end)

-- ============================================================
-- 4. Putting a whole pose on
-- ============================================================
-- Your game sends a pose (a built-in one, or one you saved) as two
-- lists, the bones' names and their turns, with its name for the
-- undo list. setPose checks every number, and refuses a pose with
-- none of this ragdoll's bones; we check the lists match.
--
-- `tipsBack` then turns the whole body back around its own side,
-- the line through its hips: 90 lies it on its back.

local function tipBack(ragdoll: ServerEntity, degrees: number)
    local left, right = ragdoll:getBone("thigh_l"), ragdoll:getBone("thigh_r")
    local side = if left and right then left.position - right.position else vector.zero
    if degrees ~= 0 and vector.magnitude(side) > 0.01 then
        ragdoll.bones[1]:turn(vector.normalize(side), -degrees)
    end
end

Net.listen(Shared.PoseApply, function(player, request)
    local held = heldFor(player)
    local isMatched = #request.bones == #request.turns and #request.bones > 0
    if not (held and isMatched and math.abs(request.tipsBack) <= MOST_TIP) then
        return
    end
    local pose: Pose = {}
    for index, name in request.bones do
        pose[name] = request.turns[index]
    end
    local ragdoll = held.ragdoll
    undoable(player, ragdoll, string.sub(request.name, 1, MOST_NAME), function()
        ragdoll:setPose(pose)
        tipBack(ragdoll, request.tipsBack)
    end)
end)

-- Another server mod can put a built-in pose on a ragdoll by its
-- name, frozen so it holds:
--
--   Messages.post("tools:pose", { id = ragdoll.id, preset = "Sitting" })
--
-- It's the mod's own doing, so it goes on nobody's undo list.
Messages.listen("tools:pose", function(data: any)
    local ragdoll = if type(data) == "table" and type(data.id) == "number" then Entities.get(data.id) else nil
    if not ragdoll or #ragdoll.bones == 0 then
        return
    end
    for _, preset in Presets.PRESETS do
        if preset.name == data.preset then
            pcall(function()
                ragdoll:setPose(preset.bones, { frozen = true })
                tipBack(ragdoll, preset.tipsBack or 0)
            end)
            return
        end
    end
end)

Net.listen(Shared.PoseSettings, function(player, picked)
    local settings = settingsOf(player)
    settings.angle = math.clamp(picked.angle, SMALLEST_ANGLE, LARGEST_ANGLE)
    settings.grid = math.clamp(picked.grid, SMALLEST_GRID, LARGEST_GRID)
end)

Events.PlayerLeft:connect(function(player)
    heldByPlayer[player.matchId] = nil
end)

-- ============================================================
-- 5. Share codes (server/modules/sharing.luau)
-- ============================================================
-- A pose code is the picked ragdoll's pose: each bone's turn by name.
local MOST_BONES = 256

local function codeOf(player: ServerPlayer): JsonValue?
    local held = heldFor(player)
    local pose = if held then held.ragdoll:getPose() else nil
    if not pose then
        return nil
    end
    local bones: { [string]: JsonValue } = {}
    for name, turn in pose do
        local numbers: { JsonValue } = { turn.x, turn.y, turn.z }
        bones[name] = numbers
    end
    return { bones = bones }
end

-- Puts a pose code on the picked ragdoll, checked: names of the right
-- size, real numbers. setPose checks the rest.
local function putCode(player: ServerPlayer, data: any): string?
    local held = heldFor(player)
    if not held then
        return "Pick a ragdoll with Pose first."
    end
    local pose: Pose = {}
    local count = 0
    for name, numbers in if type(data.bones) == "table" then data.bones else {} do
        local isTurn = type(numbers) == "table" and type(numbers[1]) == "number" and type(numbers[2]) == "number" and type(numbers[3]) == "number"
        if type(name) == "string" and #name <= 128 and isTurn and count < MOST_BONES then
            pose[name] = vector.create(numbers[1], numbers[2], numbers[3])
            count += 1
        end
    end
    if count == 0 then
        return "That pose code has no bones in it."
    end
    local ragdoll = held.ragdoll
    local isPut = false
    undoable(player, ragdoll, "pasted pose", function()
        ragdoll:setPose(pose)
        isPut = true
    end)
    return if isPut then nil else "None of that pose's bones are this body's."
end

return table.freeze({
    use = use,
    letGo = letGo,
    codeOf = codeOf,
    putCode = putCode,
})
