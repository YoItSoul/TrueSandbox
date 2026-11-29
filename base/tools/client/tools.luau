--!strict

-- ============================================================
-- The tool gun: how it looks
-- ============================================================
-- The server does the work (server/tools.luau). This file shows
-- it on your screen:
--
--   - which tool you have, at the bottom of the screen (with what
--     it does and its keys, unless hints are off in the settings)
--   - your hand making a finger gun while the tool gun is out
--   - a lasso line from your fingertips to the first object you
--     caught, until you catch the second
--   - a crack and a flick of the wrist when you whip something
--   - paint and thruster flames, on every player's screen
--   - Precision's box and keys (client/modules/precision_view.luau)
--   - Pose's mark on the bone you picked, its keys, and your poses
--     (client/modules/pose_view.luau and pose_library.luau)
--   - Camera's view lines and keys, and looking through cameras
--     (client/modules/camera_view.luau)
-- ============================================================

local Shared = require("../shared/tools")
local KeyWords = require("./modules/key_words")
local PrecisionView = require("./modules/precision_view")
local PoseView = require("./modules/pose_view")
local PoseLibrary = require("./modules/pose_library")
local CameraView = require("./modules/camera_view")
local ToolHints = require("./modules/tool_hints")

-- ============================================================
-- 1. Knowing what the tool gun is doing
-- ============================================================
-- The server writes your tool (`tool`) and the object you've
-- lassoed (`toolLassoed`) into player values only you can see. A
-- tool another mod defined can lasso the world, and then it writes
-- the point instead (`toolLassoedPoint`).

-- Before you've spawned there's no local player to ask.
local function isHoldingToolGun(): boolean
    if not LocalPlayer:isValid() then
        return false
    end
    local weapon = LocalPlayer.activeWeapon
    return weapon ~= nil and weapon.name == Shared.Weapon.name
end

local function currentTool(): Shared.Tool
    return Shared.allTools()[LocalPlayer:getValue("tool", 1)] or Shared.TOOLS[1]
end

local function lassoedPoint(): vector?
    local object = LocalPlayer:getEntity("toolLassoed")
    if object then
        return object.position
    end
    local point = LocalPlayer:getValue("toolLassoedPoint") :: any
    if type(point) ~= "table" then
        return nil
    end
    return vector.create(point.x, point.y, point.z)
end

-- A finger's last bone starts at its last knuckle, so the tip is
-- about a fingertip's length further along the finger.
local FINGERTIP_LENGTH = 0.025

local function fingertip(finger: string): vector?
    local middleKnuckle = Arms.bonePosition(`{finger}_02_r`)
    local lastKnuckle = Arms.bonePosition(`{finger}_03_r`)
    if not (middleKnuckle and lastKnuckle) then
        return nil
    end
    return lastKnuckle + vector.normalize(lastKnuckle - middleKnuckle) * FINGERTIP_LENGTH
end

local function fingertips(): vector?
    local index = fingertip("index")
    local middle = fingertip("middle")
    return if index and middle then (index + middle) / 2 else nil
end

-- ============================================================
-- 2. Which tool you have
-- ============================================================
-- A light card at the bottom of the screen, only while the tool gun
-- is out: the tool's name, and under it, in smaller grey text, what
-- it does and its keys (client/modules/tool_hints.luau writes those
-- lines). With hints turned off in the game's settings, just the
-- name. The card never catches the pointer (clickThrough).

local card = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = -32 },
    box = "card",
    gap = 2,
    clickThrough = true,
    visible = false,
})
local nameLabel = UI.label({ parent = card, text = "", role = "heading" })
local hintLabel = UI.label({ parent = card, text = "", role = "small" })


-- The keys and the hints switch only change in the settings
-- window, so they're read when the words are first needed and
-- again after it closes, or when the player picks up a controller
-- or goes back to the keyboard. Every frame only checks which tool
-- it is and whether Precision holds something.
local words: KeyWords.Words? = nil
local showsHints = Accessibility.current().hints
local shownTool: Shared.Tool? = nil
local shownHolding = false

Events.SettingsClosed:connect(function()
    words = nil
    showsHints = Accessibility.current().hints
    shownTool = nil
end)
Events.InputDeviceChanged:connect(function()
    words = nil
    shownTool = nil
end)

local function hintFor(tool: Shared.Tool, isHolding: boolean): string
    if not showsHints then
        return ""
    end
    local named = words or KeyWords.current(ToolHints.HINT_ACTIONS)
    words = named
    if not isHolding then
        return ToolHints.toolKeys(tool, named)
    end
    return ToolHints.holdingKeys(tool.name, named)
end

-- Whatever covers the middle of the screen (the pause menu, the
-- scoreboard, a menu) says so with "base:hud_covered"; the card
-- steps aside until it's gone.
local coveredBy: { [string]: boolean } = {}
Messages.listen("base:hud_covered", function(data: any)
    if type(data) == "table" and type(data.by) == "string" then
        coveredBy[data.by] = if data.covered == true then true else nil
    end
end)

local function showTool()
    -- In a vehicle's seat the vehicle's card takes this spot. While
    -- you're dead, or a menu has the mouse, the card steps aside.
    card.visible = isHoldingToolGun() and not LocalPlayer.seat and LocalPlayer.isAlive and not Input.isMouseFree() and next(coveredBy) == nil
    local tool = currentTool()
    local isHolding = tool.kind == "pick" and LocalPlayer:getValue("toolPicked") ~= nil
    if tool == shownTool and isHolding == shownHolding then
        return
    end
    shownTool, shownHolding = tool, isHolding
    local hint = hintFor(tool, isHolding)
    nameLabel.text = Shared.titleOf(tool)
    hintLabel.text = hint
    hintLabel.visible = hint ~= ""
end

PrecisionView.start(function()
    return isHoldingToolGun() and currentTool().name == "Precision"
end)

-- Pose's keys wait while its poses window is open, since you may be
-- typing a pose's name there.
local function isPosing(): boolean
    return isHoldingToolGun() and currentTool().name == "Pose"
end
PoseView.start(function()
    return isPosing() and not PoseLibrary.isOpen()
end)
PoseLibrary.start(isPosing)

CameraView.start(function()
    return isHoldingToolGun() and currentTool().name == "Camera"
end)

-- ============================================================
-- 3. The hand
-- ============================================================
-- The same finger gun the hand uses (see base/hand), made from
-- the arms pack's "hand_finger_gun" shape and a few bone turns:
-- the right hand low on the right with the fingers pointing in
-- toward the middle of the screen, and the left arm down out of
-- view. A whip adds a quick flick of the wrist on top, as its own
-- pose that comes and goes.

local POSE_TURNS = {
    upperarm_r = vector.create(-5, -25, 7),
    lowerarm_r = vector.create(-46, -45, 56),
    hand_r = vector.create(-2, 40, 30),
    upperarm_l = vector.create(60, 0, 0),
}
local FLICK = { hand_r = vector.create(0, 35, 0) }
local FLICK_SECONDS = 0.12

local isPosed = false

local function poseHand()
    local wantsPose = isHoldingToolGun()
    if wantsPose == isPosed then
        return
    end
    isPosed = wantsPose
    if wantsPose then
        Arms.pose("toolShape", "hand_finger_gun")
        Arms.pose("toolTurns", POSE_TURNS)
    else
        Arms.clear("toolShape")
        Arms.clear("toolTurns")
    end
end

local function flick()
    Arms.pose("toolFlick", FLICK, { blendSeconds = 0.04 })
    Timers.after(FLICK_SECONDS, function()
        Arms.clear("toolFlick", { blendSeconds = 0.15 })
    end)
end

-- ============================================================
-- 4. The lasso and the whip
-- ============================================================
-- Both are beams (see the Effects page). A lasso is a rope that
-- sags a little between your hand and what you caught. We start
-- one long rope when you catch something, move its ends every
-- frame, and start a new one when the length changes a lot, so
-- the sag still looks right. A whip is a short crackle that fades
-- by itself.

local LASSO_SAG = 0.06 -- How much the lasso sags for each meter of length.
local RESAG_CHANGE = 0.25 -- Start a new rope once the length changes by a quarter.

local ROPE_COLOR = { r = 0.62, g = 0.48, b = 0.3, a = 1 }

local WHIP: BeamOptions = {
    style = "lightning",
    width = 0.03,
    duration = 0.15,
    brightness = 2,
    color = { r = 0.95, g = 0.85, b = 0.6, a = 1 },
}

local lasso: { rope: BeamHandle, length: number }? = nil

local function stopLasso()
    if lasso then
        lasso.rope:stop()
        lasso = nil
    end
end

local function drawLasso()
    local start = fingertips()
    local caught = lassoedPoint()
    if not (start and caught and isHoldingToolGun()) then
        stopLasso()
        return
    end
    local length = vector.magnitude(caught - start)
    local hasRope = lasso ~= nil and lasso.rope:isValid()
    if lasso and hasRope and math.abs(length - lasso.length) <= lasso.length * RESAG_CHANGE then
        lasso.rope.from = start
        lasso.rope.to = caught
        return
    end
    stopLasso()
    lasso = {
        length = length,
        rope = Effects.beam(start, caught, {
            style = "rope",
            width = 0.02,
            duration = 3600,
            sag = length * LASSO_SAG,
            color = ROPE_COLOR,
        }),
    }
end

Net.listen(Shared.Whipped, function(payload)
    local target = payload.entity
    local start = fingertips()
    if target and start then
        Effects.beam(start, target.position, WHIP)
    end
    flick()
end)

-- A tool another mod defined can whip the world: the crack goes to
-- the point.
Net.listen(Shared.WhippedAt, function(payload)
    local start = fingertips()
    if start then
        Effects.beam(start, payload.point, WHIP)
    end
    flick()
end)

-- ============================================================
-- 5. Paint
-- ============================================================
-- Nothing to do here: the server sets the object's color, and the
-- game shows it to every player. (Client code can still change how
-- things look just for you, with Materials.)

-- ============================================================
-- 6. Thruster flames
-- ============================================================
-- Every client remembers each thruster and keeps a flame on it
-- while it runs, pointing opposite to the way it pushes. Each
-- flame is one long beam whose ends we move every frame.
-- The spot and the push are in the object's own space, so
-- `toWorld` keeps the flame stuck on as the object tumbles.

local FLAME_LENGTH = 0.5

local FLAME: BeamOptions = {
    style = "laser",
    width = 0.12,
    duration = 3600,
    brightness = 3,
    color = { r = 1, g = 0.55, b = 0.15, a = 1 },
}

type Flame = { entity: number, point: vector, push: vector, running: boolean, beam: BeamHandle? }

local flames: { [number]: Flame } = {}

local function putOut(flame: Flame?)
    if flame and flame.beam then
        flame.beam:stop()
        flame.beam = nil
    end
end

local function remember(id: number, flame: Flame)
    putOut(flames[id])
    flames[id] = flame
end

-- Thrusters fitted before we joined, or on objects that come into
-- range, are listed in the object's "thrusters" value.
local function readStoredThrusters(object: Entity)
    for id, thruster in object:getValue("thrusters", {} :: { [string]: any }) do
        remember(tonumber(id) :: number, {
            entity = object.id,
            point = vector.create(thruster.point.x, thruster.point.y, thruster.point.z),
            push = vector.create(thruster.push.x, thruster.push.y, thruster.push.z),
            running = thruster.running,
        })
    end
end

for _, object in Entities.withTag("thrusted") do
    readStoredThrusters(object)
end
Events.EntityStreamedIn:connect(readStoredThrusters)

Net.listen(Shared.Thrusted, function(payload)
    local flame: Flame = { entity = payload.entity, point = payload.point, push = payload.push, running = payload.running }
    remember(payload.id, flame)
end)

Net.listen(Shared.ThrusterSwitched, function(payload)
    local flame = flames[payload.id]
    if flame then
        flame.running = payload.running
    end
end)

local function drawFlames()
    for id, flame in flames do
        local object = Entities.get(flame.entity)
        if not object then
            putOut(flame)
            flames[id] = nil
        elseif not flame.running then
            putOut(flame)
        else
            local start = object:toWorld(flame.point)
            local tip = start + object:toWorldDirection(-flame.push) * FLAME_LENGTH
            if flame.beam and flame.beam:isValid() then
                flame.beam.from = start
                flame.beam.to = tip
            else
                flame.beam = Effects.beam(start, tip, FLAME)
            end
        end
    end
end

-- ============================================================
-- 7. Every frame
-- ============================================================

Events.Update:connect(function()
    if not LocalPlayer:isValid() then
        return -- Not in the game yet.
    end
    showTool()
    poseHand()
    drawLasso()
    drawFlames()
end)
