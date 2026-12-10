--!strict

-- ============================================================
-- The Pose Viewer
-- ============================================================
-- Type `pose_viewer` in the console (the key under Escape) to
-- look inside any rigged model (bodies, arms, guns
-- with moving parts). It stands the model in front of you and
-- draws its skeleton as lines, so you can:
--
--   * See every bone's name; dots show how deep it sits under
--     its parents. The model starts see-through so the bones
--     show; "Draw the model" switches to solid or bones only.
--   * Play its clips, pause them, and step through them a tenth
--     of a second at a time.
--   * Pick a bone and turn it on X, Y, and Z, on top of the clip.
--   * Copy the bone names, or copy your pose as code for
--     Arms.pose or preview:pose.
--
-- `pose_viewer` again (or a controller's B) closes it and removes
-- the model. It's an action too, with no key to start with: put it
-- on one in Settings, Keys ("Mod tools").
--
-- It's built only from the public API: Models.names and
-- Models.get read what's in a model, Models.preview stands it in
-- the world, Lines.draw draws the bones, UI.copy copies. The
-- windows are made in client/modules/pose_window.luau.
-- ============================================================

local BoneList = require("./modules/bone_list")
local PoseWindow = require("./modules/pose_window")

-- ============================================================
-- 1. Settings and state
-- ============================================================

local DISTANCE = 2.5 -- meters in front of you
local STEPS = { 5, 15, 45 } -- degrees per press
local STEP_NAMES = { "5 degrees", "15 degrees", "45 degrees" }
local SEE_THROUGH = { 0.7, 0, 1 }
local SEE_THROUGH_NAMES = { "See-through", "Solid", "Bones only" }

local colors = UI.getTheme().colors
local BONE_COLOR = colors.blue
local PICKED_COLOR = colors.accent

local rigs: { string } = {}
local rigIndex = 1
local info: ModelDescriptor? = nil
local preview: ModelPreview? = nil
local clipIndex = 0 -- 0 is the rest pose
local isPlaying = false
local clipTime = 0
local pickedBone: string? = nil
local turns: { [string]: vector } = {}
local stepIndex = 2
local seeThroughIndex = 1

-- ============================================================
-- 2. Standing the model in front of you
-- ============================================================
-- A ray straight down from a point ahead of your eyes finds the
-- floor. The model turns to face you.

local function placeInFront(): (vector, vector)
    local look = LocalPlayer.lookDirection
    local flat = vector.normalize(vector.create(look.x, 0, look.z))
    local ahead = LocalPlayer.eyePosition + flat * DISTANCE
    local down = vector.create(0, -1, 0)
    local floor = Physics.raycast(ahead, down, { range = 5, ignore = { LocalPlayer } })
    local standing = if floor then floor.point else ahead - vector.create(0, 1.6, 0)
    local facing = math.deg(math.atan2(-flat.x, -flat.z))
    return standing, vector.create(0, facing, 0)
end

local function currentClip(): ClipDescriptor?
    local shown = info
    return if shown and clipIndex > 0 then shown.clips[clipIndex] else nil
end

local function bonesOf(): { BoneDescriptor }
    local shown = info
    return if shown then shown.bones else {}
end

local function applyClip()
    local clip = currentClip()
    if not preview then
        return
    end
    if clip then
        preview:play(clip.name, { time = clipTime, speed = if isPlaying then 1 else 0 })
    else
        preview:stop()
    end
end

local function showModel()
    if preview then
        preview:destroy()
    end
    preview, info, clipIndex, clipTime, pickedBone = nil, nil, 0, 0, nil
    table.clear(turns)
    if #rigs == 0 then
        return
    end
    local name = rigs[rigIndex]
    local position, rotation = placeInFront()
    info = Models.get(name)
    local shown = Models.preview(name, position, { rotation = rotation })
    shown.seeThrough = SEE_THROUGH[seeThroughIndex]
    preview = shown
end

-- ============================================================
-- 4. The window
-- ============================================================

local view = PoseWindow.build({ look = SEE_THROUGH_NAMES, steps = STEP_NAMES })
view.bone.step.selected = stepIndex
view.look.selected = seeThroughIndex

local boneButtons: BoneList.Buttons = {}

local function seconds(value: number): string
    return string.format("%.2f", value)
end

local function refreshTime()
    local clip = currentClip()
    view.clip.time.text = if clip
        then `{seconds(clipTime)} of {seconds(clip.duration)} seconds`
        else "The rest pose doesn't move"
end

local function refreshText()
    view.model.name.text = if #rigs == 0 then "No rigged models loaded" else rigs[rigIndex]
    local clip = currentClip()
    view.clip.name.text = if clip then clip.name else "Rest pose"
    view.clip.play.text = if isPlaying then "Pause" else "Play"
    refreshTime()
    local bone = pickedBone
    view.bone.turn.text = if bone
        then `{bone}: {BoneList.turnText(turns[bone] or vector.zero)}`
        else "Pick a bone in the list"
end

local function rebuildBoneList()
    boneButtons = BoneList.fill(view.boneList, view.boneWidth, bonesOf())
    for name, button in boneButtons do
        button.pressed:connect(function()
            pickedBone = name
            BoneList.highlight(boneButtons, name)
            refreshText()
        end)
    end
end

local function turnPicked(axis: vector)
    local bone, shown = pickedBone, preview
    if not bone or not shown then
        return
    end
    turns[bone] = (turns[bone] or vector.zero) + axis * STEPS[stepIndex]
    shown:setPose(turns)
    refreshText()
end

for _, turn in view.bone.turnButtons do
    turn.button.pressed:connect(function()
        turnPicked(turn.direction)
    end)
end

-- ============================================================
-- 5. Buttons
-- ============================================================

local function pickModel(step: number)
    if #rigs == 0 then
        return
    end
    rigIndex = (rigIndex - 1 + step) % #rigs + 1
    showModel()
    rebuildBoneList()
    refreshText()
end

local function pickClip(step: number)
    local shown = info
    local count = if shown then #shown.clips else 0
    clipIndex = (clipIndex + step) % (count + 1)
    clipTime = 0
    applyClip()
    refreshText()
end

local function nudgeTime(step: number)
    local clip = currentClip()
    if clip then
        isPlaying = false
        clipTime = math.clamp(clipTime + step, 0, clip.duration)
        applyClip()
        refreshText()
    end
end

local function onPress(button: UIButton, action: (number) -> (), amount: number)
    button.pressed:connect(function()
        action(amount)
    end)
end

onPress(view.model.previous, pickModel, -1)
onPress(view.model.next, pickModel, 1)
onPress(view.clip.previous, pickClip, -1)
onPress(view.clip.next, pickClip, 1)
onPress(view.clip.back, nudgeTime, -0.1)
onPress(view.clip.forward, nudgeTime, 0.1)

view.clip.play.pressed:connect(function()
    isPlaying = not isPlaying
    applyClip()
    refreshText()
end)

view.look.changed:connect(function(index)
    seeThroughIndex = index
    if preview then
        preview.seeThrough = SEE_THROUGH[seeThroughIndex]
    end
end)

view.bone.step.changed:connect(function(index)
    stepIndex = index
end)

view.bone.resetBone.pressed:connect(function()
    if pickedBone and preview then
        turns[pickedBone] = nil
        preview:setPose(turns)
        refreshText()
    end
end)

view.bone.resetAll.pressed:connect(function()
    table.clear(turns)
    if preview then
        preview:setPose(turns)
    end
    refreshText()
end)

view.copyPose.pressed:connect(function()
    UI.copy(BoneList.poseAsCode(turns))
end)

view.copyNames.pressed:connect(function()
    UI.copy(BoneList.namesText(bonesOf()))
end)

-- ============================================================
-- 6. Opening, closing, and drawing the skeleton
-- ============================================================

-- The skeleton is drawn each frame only while the viewer is open.
local everyFrame: () -> ()
local frameListener: Connection? = nil

local function open()
    if not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
    view.window.visible = true
    view.bonesWindow.visible = true
    rigs = Models.names({ kind = "rig" })
    rigIndex = math.clamp(rigIndex, 1, math.max(#rigs, 1))
    showModel()
    rebuildBoneList()
    refreshText()
    view.clip.play:focus()
end

local function close()
    view.window.visible = false
    view.bonesWindow.visible = false
    if preview then
        preview:destroy()
        preview = nil
    end
    if frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function toggle()
    if view.window.visible then
        close()
    else
        open()
    end
end

local poseKey = Input.action("pose_viewer", {
    title = "Open the Pose Viewer",
    category = "Mod tools",
})
poseKey.pressed:connect(toggle)
Console.command("pose_viewer", { help = "pose_viewer: opens or closes the Pose Viewer" }, toggle)

-- B, the menus' back key, closes it (backPressed). Escape is the
-- back key too, but it's also the pause key, so backPressed leaves
-- Escape to the pause menu.
view.window.backPressed:connect(close)

function everyFrame()
    local shown = preview
    if not shown then
        return
    end
    if isPlaying then
        clipTime = shown.time
        refreshTime()
    end
    local positions = shown:bonePositions()
    for _, bone in bonesOf() do
        local from = if bone.parent then positions[bone.parent] else nil
        local to = positions[bone.name]
        if from and to then
            local color = if bone.name == pickedBone then PICKED_COLOR else BONE_COLOR
            Lines.draw(from, to, { width = 0.01, color = color, onTop = true })
        end
    end
end
