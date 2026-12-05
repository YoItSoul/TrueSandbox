--!strict

-- ============================================================
-- The tool gun: Face
-- ============================================================
-- Poses a ragdoll's face:
--
--   Left click a ragdoll   -> pick its face
--   Page Up / Page Down    -> pick the row before or after: the jaw,
--                             the eyelids (on a body with eyelid
--                             bones), and a row for each of the
--                             model's shape keys
--   Up / Down              -> raise or lower the picked row a step
--   Home                   -> the next expression: neutral, talking,
--                             smiling, surprised, angry, sleepy,
--                             looking left, and more
--                             (shared/face_presets.luau)
--   Right click            -> the eyes look at what you aim at, or
--                             follow you when you aim at the face
--   End                    -> the eyes look ahead again
--
-- The jaw and eyelids are drawn bones, turned around the body's own
-- side-to-side line wherever the rig has them
-- (server/modules/bone_axes.luau). The eyes aim with
-- Animation.aimEyes, and shape keys are weighed with setShapes. We
-- keep the face's numbers on the ragdoll in a value, "tools:face",
-- so picking it again shows them and a save keeps them.
--
-- Every change goes on your undo list, and your game
-- (client/modules/face_view.luau) turns keys into requests that this
-- file checks: you only ever pose what you may change.
-- ============================================================

local Shared = require("../../shared/tools")
local Presets = require("../../shared/face_presets")
local BoneAxes = require("./bone_axes")

local VALUE = "tools:face"
local STEP = 0.1
local JAW_OPEN = 22 -- degrees the jaw turns wide open
local LID_CLOSE = 35 -- degrees an upper eyelid turns shut
local LOOK_REACH = 300 -- meters, for what the eyes look at
local LOOK_AHEAD = 3 -- meters ahead of the head a preset's eyes look
local MOST_TEXT = 80

-- Where the eyes look: ahead, a way from the body (a preset's), a
-- point in the world, or a player they follow, by matchId.
type Eyes = { kind: "ahead" | "way" | "point" | "player", at: vector?, who: string? }
type Face = { jaw: number, lids: number, eyes: Eyes }
type Row = { kind: "jaw" | "lids" | "shape", name: string }
type Held = { ragdoll: ServerEntity, row: number, preset: number }

local heldByPlayer: { [string]: Held } = {}

-- ============================================================
-- 1. Reading and writing a face
-- ============================================================

local function vectorFrom(value: any): vector?
    if type(value) == "table" and type(value[1]) == "number" and type(value[2]) == "number" and type(value[3]) == "number" then
        return vector.create(value[1], value[2], value[3])
    end
    return nil
end

local function faceOf(ragdoll: ServerEntity): Face
    local kept = ragdoll:getValue(VALUE) :: any
    local face: Face = { jaw = 0, lids = 0, eyes = { kind = "ahead" } }
    if type(kept) ~= "table" then
        return face
    end
    face.jaw = if type(kept.jaw) == "number" then math.clamp(kept.jaw, 0, 1) else 0
    face.lids = if type(kept.lids) == "number" then math.clamp(kept.lids, 0, 1) else 0
    local eyes = kept.eyes
    if type(eyes) == "table" and (eyes.kind == "way" or eyes.kind == "point" or eyes.kind == "player") then
        face.eyes = { kind = eyes.kind, at = vectorFrom(eyes.at), who = if type(eyes.who) == "string" then eyes.who else nil }
    end
    return face
end

local function faceData(face: Face): JsonValue
    local at, who = face.eyes.at, face.eyes.who
    local eyes: { [string]: JsonValue } = { kind = face.eyes.kind }
    if who then
        eyes.who = who
    end
    if at then
        local numbers: { JsonValue } = { at.x, at.y, at.z }
        eyes.at = numbers
    end
    return { jaw = face.jaw, lids = face.lids, eyes = eyes }
end

local function hasBone(model: string, name: string): boolean
    local descriptor = Models.get(model)
    if descriptor then
        for _, bone in descriptor.bones do
            if bone.name == name then
                return true
            end
        end
    end
    return false
end

local function shapesOf(model: string): { string }
    local descriptor = Models.get(model)
    return if descriptor then descriptor.shapes else {}
end

-- A turn of the bone around the body's side-to-side line.
local function sideTurn(model: string, bone: string, degrees: number): vector
    local axis = BoneAxes.sideToSideIn(model, bone) or vector.create(1, 0, 0)
    return BoneAxes.turnAround(axis, degrees)
end

-- ============================================================
-- 2. Showing a face
-- ============================================================

local function aimEyes(ragdoll: ServerEntity, eyes: Eyes)
    local target: (vector | Entity | Person)? = nil
    local head = ragdoll:getBone("head")
    if eyes.kind == "point" then
        target = eyes.at
    elseif eyes.kind == "player" and eyes.who then
        target = Players.get(eyes.who)
    elseif eyes.kind == "way" and eyes.at and head then
        target = head.position + Rotation.apply(ragdoll.rotation, vector.normalize(eyes.at)) * LOOK_AHEAD
    end
    -- A body with no eyes refuses, and the rest of the face still shows.
    pcall(Animation.aimEyes, ragdoll, target)
end

local function show(ragdoll: ServerEntity, face: Face)
    local model = ragdoll.model
    local pose: Pose = {}
    if hasBone(model, "jaw") then
        pose.jaw = sideTurn(model, "jaw", face.jaw * JAW_OPEN)
    end
    for _, side in { "l", "r" } do
        if hasBone(model, `eyelid_u_{side}`) then
            pose[`eyelid_u_{side}`] = sideTurn(model, `eyelid_u_{side}`, face.lids * LID_CLOSE)
        end
        if hasBone(model, `eyelid_d_{side}`) then
            pose[`eyelid_d_{side}`] = sideTurn(model, `eyelid_d_{side}`, -face.lids * LID_CLOSE * 0.4)
        end
    end
    if next(pose) then
        pcall(ragdoll.setPose, ragdoll, pose, nil)
    end
    aimEyes(ragdoll, face.eyes)
    ragdoll:setValue(VALUE, faceData(face))
end

-- Only the shapes the model has, each kept from 0 to 1.
local function knownShapes(model: string, shapes: { [string]: number }): { [string]: number }
    local has = shapesOf(model)
    local kept: { [string]: number } = {}
    for name, weight in shapes do
        if table.find(has, name) then
            kept[name] = math.clamp(weight, 0, 1)
        end
    end
    return kept
end

-- Every shape the model has: these weights, and the rest at 0.
local function setAllShapes(ragdoll: ServerEntity, shapes: { [string]: number })
    local all: { [string]: number } = {}
    for _, name in shapesOf(ragdoll.model) do
        all[name] = shapes[name] or 0
    end
    if next(all) then
        pcall(ragdoll.setShapes, ragdoll, all)
    end
end

-- ============================================================
-- 3. Undo, and telling your game
-- ============================================================

-- The change is made, then one step on the undo list puts back the
-- face's numbers, its eyes, and its shapes as they were.
local function undoable(player: ServerPlayer, ragdoll: ServerEntity, text: string, change: () -> ())
    local face, shapes = faceOf(ragdoll), ragdoll:getShapes()
    change()
    Undo.add(player, {
        text = string.sub(`Face: {text}`, 1, MOST_TEXT),
        entities = { ragdoll },
        undo = function()
            if ragdoll:isValid() then
                setAllShapes(ragdoll, shapes)
                show(ragdoll, face)
            end
        end,
    })
end

local function rowsOf(model: string): { Row }
    local rows: { Row } = {}
    local function add(kind: "jaw" | "lids" | "shape", name: string)
        local row: Row = { kind = kind, name = name }
        table.insert(rows, row)
    end
    if hasBone(model, "jaw") then
        add("jaw", "Jaw")
    end
    if hasBone(model, "eyelid_u_l") or hasBone(model, "eyelid_u_r") then
        add("lids", "Eyelids")
    end
    for _, name in shapesOf(model) do
        add("shape", name)
    end
    return rows
end

local function eyesText(eyes: Eyes): string
    return if eyes.kind == "player" then "Eyes follow you"
        elseif eyes.kind == "point" then "Eyes on a point"
        elseif eyes.kind == "way" then "Eyes look away"
        else "Eyes ahead"
end

local function share(player: ServerPlayer)
    local held = heldByPlayer[player.matchId]
    if not held or not held.ragdoll:isValid() then
        player:removeValue("faceShown")
        return
    end
    local face, shapes = faceOf(held.ragdoll), held.ragdoll:getShapes()
    local rows: { JsonValue } = {}
    for _, row in rowsOf(held.ragdoll.model) do
        local value = if row.kind == "jaw" then face.jaw elseif row.kind == "lids" then face.lids else shapes[row.name] or 0
        local shownRow: JsonValue = { name = row.name, value = value }
        table.insert(rows, shownRow)
    end
    local preset = Presets.PRESETS[held.preset]
    local shown: JsonValue = {
        rows = rows,
        picked = held.row,
        preset = if preset then preset.name else nil,
        eyes = eyesText(face.eyes),
    }
    player:setValue("faceShown", shown, { visibleTo = "owner" })
end

-- ============================================================
-- 4. Clicks and keys
-- ============================================================

local function use(player: ServerPlayer, reach: number): boolean
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = reach, ignore = { player } })
    local ragdoll = if hit then hit.entity else nil
    if not ragdoll or not ragdoll:allows(player) or #ragdoll.bones == 0 then
        return false
    end
    if #rowsOf(ragdoll.model) == 0 and not hasBone(ragdoll.model, "eye_l") then
        Messages.post("chat:tell", { matchId = player.matchId, text = "This body has no face to pose: no jaw, eyes, eyelids, or shape keys." })
        return false
    end
    local was = heldByPlayer[player.matchId]
    heldByPlayer[player.matchId] = { ragdoll = ragdoll, row = 1, preset = if was then was.preset else 0 }
    share(player)
    return true
end

local function letGo(player: ServerPlayer)
    heldByPlayer[player.matchId] = nil
    share(player)
end

local function stillHeld(player: ServerPlayer): Held?
    local held = heldByPlayer[player.matchId]
    if held and held.ragdoll:isValid() and held.ragdoll:allows(player) then
        return held
    end
    if held then
        letGo(player)
    end
    return nil
end

local function adjust(player: ServerPlayer, held: Held, steps: number)
    local ragdoll = held.ragdoll
    local row = rowsOf(ragdoll.model)[held.row]
    if not row then
        return
    end
    undoable(player, ragdoll, string.lower(row.name), function()
        if row.kind == "shape" then
            local now = ragdoll:getShapes()[row.name] or 0
            pcall(ragdoll.setShapes, ragdoll, { [row.name] = math.clamp(now + steps * STEP, 0, 1) })
            return
        end
        local face = faceOf(ragdoll)
        if row.kind == "jaw" then
            face.jaw = math.clamp(face.jaw + steps * STEP, 0, 1)
        else
            face.lids = math.clamp(face.lids + steps * STEP, 0, 1)
        end
        show(ragdoll, face)
    end)
end

local function nextPreset(player: ServerPlayer, held: Held)
    held.preset = held.preset % #Presets.PRESETS + 1
    local preset = Presets.PRESETS[held.preset]
    local ragdoll = held.ragdoll
    undoable(player, ragdoll, string.lower(preset.name), function()
        local eyes: Eyes = if preset.eyes then { kind = "way", at = preset.eyes } else { kind = "ahead" }
        setAllShapes(ragdoll, knownShapes(ragdoll.model, preset.shapes or {}))
        show(ragdoll, { jaw = preset.jaw, lids = preset.lids, eyes = eyes })
    end)
end

local function setEyes(player: ServerPlayer, held: Held, eyes: Eyes, text: string)
    undoable(player, held.ragdoll, text, function()
        local face = faceOf(held.ragdoll)
        face.eyes = eyes
        show(held.ragdoll, face)
    end)
end

-- A right click: the eyes look where you aim, or follow you.
local function lookHere(player: ServerPlayer)
    local held = stillHeld(player)
    if not held then
        return
    end
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, { range = LOOK_REACH, ignore = { player } })
    if hit and hit.entity == held.ragdoll then
        setEyes(player, held, { kind = "player", who = player.matchId }, "look at you")
    elseif hit then
        setEyes(player, held, { kind = "point", at = hit.point }, "look there")
    end
    share(player)
end

Net.listen(Shared.FaceAct, function(player, request)
    local held = stillHeld(player)
    local steps = math.clamp(math.round(request.steps), -1, 1)
    if not held or steps ~= steps then
        return
    end
    if request.action == "adjust" then
        adjust(player, held, steps)
    elseif request.action == "row" then
        local count = #rowsOf(held.ragdoll.model)
        held.row = if count > 0 then (held.row - 1 + steps) % count + 1 else 1
    elseif request.action == "preset" then
        nextPreset(player, held)
    elseif request.action == "ahead" then
        setEyes(player, held, { kind = "ahead" }, "look ahead")
    end
    share(player)
end)

-- Another server mod can put an expression on a ragdoll's face by
-- its name, like a scene setting up its actors:
--
--   Messages.post("tools:face", { id = ragdoll.id, preset = "Smiling" })
--
-- It's the mod's own doing, so it goes on nobody's undo list.
Messages.listen("tools:face", function(data: any)
    local ragdoll = if type(data) == "table" and type(data.id) == "number" then Entities.get(data.id) else nil
    if not ragdoll or #ragdoll.bones == 0 then
        return
    end
    for _, preset in Presets.PRESETS do
        if preset.name == data.preset then
            local eyes: Eyes = if preset.eyes then { kind = "way", at = preset.eyes } else { kind = "ahead" }
            setAllShapes(ragdoll, knownShapes(ragdoll.model, preset.shapes or {}))
            show(ragdoll, { jaw = preset.jaw, lids = preset.lids, eyes = eyes })
            return
        end
    end
end)

Events.PlayerLeft:connect(function(player)
    heldByPlayer[player.matchId] = nil
end)

-- ============================================================
-- 5. Share codes (server/modules/sharing.luau)
-- ============================================================
-- A face code is the jaw, the lids, the shape keys, and where the eyes
-- look as a way from the body. Eyes on a point or a player don't
-- travel to another world, so they come along as ahead.
local function codeOf(player: ServerPlayer): JsonValue?
    local held = stillHeld(player)
    if not held then
        return nil
    end
    local face = faceOf(held.ragdoll)
    local way = if face.eyes.kind == "way" then face.eyes.at else nil
    local eyes: JsonValue? = if way then { way.x, way.y, way.z } :: { JsonValue } else nil
    return { jaw = face.jaw, lids = face.lids, eyes = eyes, shapes = held.ragdoll:getShapes() :: JsonValue }
end

local function putCode(player: ServerPlayer, data: any): string?
    local held = stillHeld(player)
    if not held then
        return "Pick a face with Face first."
    end
    local ragdoll = held.ragdoll
    local way = vectorFrom(data.eyes)
    local shapes: { [string]: number } = {}
    for name, weight in if type(data.shapes) == "table" then data.shapes else {} do
        if type(name) == "string" and type(weight) == "number" and weight == weight then
            shapes[name] = weight
        end
    end
    local face: Face = {
        jaw = if type(data.jaw) == "number" and data.jaw == data.jaw then math.clamp(data.jaw, 0, 1) else 0,
        lids = if type(data.lids) == "number" and data.lids == data.lids then math.clamp(data.lids, 0, 1) else 0,
        eyes = if way and vector.magnitude(way) > 0.01 then { kind = "way", at = way } else { kind = "ahead" },
    }
    undoable(player, ragdoll, "pasted face", function()
        setAllShapes(ragdoll, knownShapes(ragdoll.model, shapes))
        show(ragdoll, face)
    end)
    share(player)
    return nil
end

return table.freeze({
    use = use,
    letGo = letGo,
    lookHere = lookHere,
    codeOf = codeOf,
    putCode = putCode,
})
