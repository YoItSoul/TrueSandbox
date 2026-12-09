--!strict

-- ============================================================
-- The tool gun: how it looks
-- ============================================================
-- The server does the work (server/tools.luau). This file shows
-- it on your screen:
--
--   - which tool you have, at the bottom of the screen (with what
--     it does and its keys, unless hints are off in the settings)
--   - a flick of the wrist when you whip something
--   - a lasso line from the tool gun's lens to the first object you
--     caught, until you catch the second
--   - a crack when you whip something
--   - paint and thruster flames, on every player's screen
--   - a see-through ghost of what a tool will place, where it'll go
--   - Precision's box and keys (client/modules/precision_view.luau),
--     and its handles to drag (client/modules/precision_handles.luau)
--   - Pose's mark on the bone you picked, its keys, and your poses
--     (client/modules/pose_view.luau and pose_library.luau)
--   - Camera's view lines and keys, and looking through cameras
--     (client/modules/camera_view.luau)
-- ============================================================

local Shared = require("../shared/tools")
local PrecisionView = require("./modules/precision_view")
local PrecisionHandles = require("./modules/precision_handles")
local CameraPathView = require("./modules/camera_path_view")
local TimelineView = require("./modules/timeline_view")
local TimelineOnion = require("./modules/timeline_onion")
local FingerView = require("./modules/finger_view")
local FaceView = require("./modules/face_view")
local ToolPresets = require("./modules/tool_presets")
local PoseView = require("./modules/pose_view")
local PoseLibrary = require("./modules/pose_library")
local CameraView = require("./modules/camera_view")
local ToolValues = require("./modules/tool_values")
local TextView = require("./modules/text_view")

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
    return Shared.allTools()[LocalPlayer:getValue("tool", 1)] or Shared.allTools()[1]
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

-- Where the beams start: the teal lens between the tool gun's
-- prongs, as it's drawn in your hands right now.
local function lens(): vector?
    return Weapons.viewModelPoint(Shared.LENS)
end

-- ============================================================
-- 2. Which tool you have
-- ============================================================
-- A light card at the bottom of the screen, only while the tool gun
-- is out: the tool's name. What a tool does is in its tooltip in the
-- spawn menu's tool list. The card never catches the pointer
-- (clickThrough).

local card = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = -32 },
    box = "card",
    gap = 2,
    clickThrough = true,
    visible = false,
})
-- The name is the game's HUD text, which grows with the screen, so it
-- reads at a glance at any size. Its sides grow with it: three
-- quarters of the text's size, like the toasts, less the card's own.
local nameRow = UI.panel({ parent = card, layout = "row", gap = 0, clickThrough = true })
local nameLeft = UI.panel({ parent = nameRow, box = "none", width = 0, height = 1 })
local nameLabel = UI.label({ parent = nameRow, text = "", role = "hud" })
local nameRight = UI.panel({ parent = nameRow, box = "none", width = 0, height = 1 })

local function fitSides()
    local sizes = UI.getTheme().sizes
    local side = math.max(0, math.round(sizes.hudText * 0.75) - sizes.gapMedium)
    nameLeft.width, nameRight.width = side, side
end
fitSides()
Events.ScreenResized:connect(fitSides)
local shownTool: Shared.Tool? = nil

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
    if tool == shownTool then
        return
    end
    shownTool = tool
    nameLabel.text = Shared.titleOf(tool)
end

local function isPrecisionOut(): boolean
    return isHoldingToolGun() and currentTool().name == "Precision"
end

PrecisionView.start(isPrecisionOut)
PrecisionHandles.start(isPrecisionOut)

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
CameraPathView.start(function()
    return isHoldingToolGun() and currentTool().name == "Camera path"
end)
ToolPresets.keepAlso("Camera path", CameraPathView.saved, CameraPathView.load)
local function isTimelineOut(): boolean
    return isHoldingToolGun() and currentTool().name == "Timeline"
end
TimelineView.start(isTimelineOut, card)
TimelineOnion.start(isTimelineOut)
FingerView.start(function()
    return isHoldingToolGun() and currentTool().name == "Finger"
end, card)
FaceView.start(function()
    return isHoldingToolGun() and currentTool().name == "Face"
end, card)

-- ============================================================
-- 3. The flick
-- ============================================================
-- You hold the tool gun in the pistol hold. A whip adds a quick
-- flick of the wrist on top, as its own pose that comes and goes.

local FLICK = { hand_r = vector.create(0, 35, 0) }
local FLICK_SECONDS = 0.12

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
-- sags a little between the tool gun's lens and what you caught. We start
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
    local start = lens()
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
    local start = lens()
    if target and start then
        Effects.beam(start, target.position, WHIP)
    end
    flick()
end)

-- A tool another mod defined can whip the world: the crack goes to
-- the point.
Net.listen(Shared.WhippedAt, function(payload)
    local start = lens()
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
-- A thruster is a kind of entity (server/modules/contraptions.luau).
-- Defining it here too, by the same name, lets this game run code
-- for each one in reach: a flame from its nozzle while its "running"
-- value says so. Each flame is one long beam whose ends we move every
-- frame. The nozzle is in the thruster's own space, so `toWorld`
-- keeps the flame stuck on as it tumbles.

local NOZZLE_TIP = vector.create(0, 0.2, 0)
local FLAME_LENGTH = 0.5

local FLAME: BeamOptions = {
    style = "laser",
    width = 0.12,
    duration = 3600,
    brightness = 3,
    color = { r = 1, g = 0.55, b = 0.15, a = 1 },
}

local flames: { [number]: BeamHandle } = {}

local function putOut(thruster: Entity)
    local flame = flames[thruster.id]
    if flame then
        flame:stop()
        flames[thruster.id] = nil
    end
end

local function drawFlame(thruster: Entity)
    if not thruster:getValue("running", false) then
        putOut(thruster)
        return
    end
    local start = thruster:toWorld(NOZZLE_TIP)
    local tip = start + thruster:toWorldDirection(vector.create(0, 1, 0)) * FLAME_LENGTH
    local flame = flames[thruster.id]
    if flame and flame:isValid() then
        flame.from = start
        flame.to = tip
    else
        flames[thruster.id] = Effects.beam(start, tip, FLAME)
    end
end

Entities.define("thruster", {
    model = "tool_thruster",
    onStep = drawFlame,
    onRemoved = putOut,
})

-- A lit stick of dynamite (server/modules/dynamite.luau) hisses and
-- throws sparks from its fuse until it goes off. The hiss is a loop
-- that follows the stick (source/make_fuse_hiss.py makes it).

local FUSE_SPARKS = Effects.define("fuse_sparks", {
    duration = 0.3,
    layers = {
        { kind = "sparks", count = { 5, 8 }, speed = { 0.1, 0.35 }, lifetime = { 0.1, 0.25 }, particleSize = { 0.01, 0.02 }, gravity = 0.2, spread = 90, color = Color.new(1, 0.7, 0.3), brightness = 6 },
    },
})
local SPARKS_EVERY = 0.08 -- seconds between bursts of sparks
local SPARKS_SCALE = 2.5 -- the bursts are drawn this much bigger, so a fuse reads from a few meters
local HISS_VOLUME = 0.7

type Fuse = { hiss: SoundHandle, nextSparks: number }
local fuses: { [number]: Fuse } = {}

local function snuff(stick: Entity)
    local fuse = fuses[stick.id]
    if fuse then
        fuse.hiss:stop()
        fuses[stick.id] = nil
    end
end

local function burnFuse(stick: Entity)
    if not stick:getValue("lit", false) then
        snuff(stick)
        return
    end
    local now = os.clock()
    local fuse = fuses[stick.id]
    if not fuse then
        fuse = { hiss = Sounds.play("fuse_hiss", { follow = stick, looping = true, volume = HISS_VOLUME }), nextSparks = now }
        fuses[stick.id] = fuse
    end
    if now >= fuse.nextSparks then
        fuse.nextSparks = now + SPARKS_EVERY
        Effects.play(FUSE_SPARKS, stick:toWorld(Shared.FUSE_TIP), { scale = SPARKS_SCALE })
    end
end

Entities.define("dynamite", {
    model = "tool_dynamite",
    onStep = burnFuse,
    onRemoved = snuff,
})

-- Words the Text tool wrote on things (client/modules/text_view.luau).
TextView.start()

-- ============================================================
-- 7. Ghosts
-- ============================================================
-- A tool that places something says what with Tools.onPreview, from
-- what you aim at and your settings for it. Each frame we ask the
-- tool you have (Tools.preview) and draw its answer see-through
-- (Models.preview), only on your screen. No answer, no ghost.
-- The tool gun's own placing tools answer here; another mod's tool
-- answers from that mod.

local GHOST_SEE_THROUGH = 0.55

Tools.onPreview("balloon", function(catch)
    local object = catch.entity
    if not object then
        return nil
    end
    return { model = "tools:tool_balloon", position = object.position + vector.create(0, Shared.BALLOON_STRING, 0) }
end)

Tools.onPreview("hoverball", function(catch)
    return { model = "tools:tool_hoverball", position = catch.point + catch.normal * Shared.HOVERBALL_GAP }
end)

Tools.onPreview("thruster", function(catch)
    return { model = "tools:tool_thruster", position = catch.point, rotation = Shared.facing(catch.normal) }
end)

Tools.onPreview("dynamite", function(catch)
    return { model = "tools:tool_dynamite", position = catch.point + catch.normal * Shared.DYNAMITE_GAP, rotation = Shared.facing(catch.normal) }
end)

Tools.onPreview("wheel", function(catch)
    return { model = "true:old_tyre", position = catch.point + catch.normal * Shared.WHEEL_GAP, rotation = Shared.facingFront(catch.normal) }
end)

local ghost: ModelPreview? = nil
local ghostModel = ""

local function hideGhost()
    if ghost then
        ghost:destroy()
        ghost = nil
        ghostModel = ""
    end
end

-- What you aim at, as far as the tool gun reaches. A tool that only
-- aims at things has nothing to show over the world.
local function aimedCatch(tool: Shared.Tool): ToolCatch?
    local hit = Physics.raycast(LocalPlayer.eyePosition, LocalPlayer.lookDirection, {
        range = LocalPlayer:getValue("toolReach", 40),
        ignore = { LocalPlayer },
    })
    if not hit or (not hit.entity and tool.aims == "entities") then
        return nil
    end
    return { entity = hit.entity, point = hit.point, normal = hit.normal, bone = if hit.entity then hit.bone else nil }
end

local function ghostFor(tool: Shared.Tool): ToolGhost?
    if not (tool.defined and card.visible) then
        return nil
    end
    local catch = aimedCatch(tool)
    if not catch then
        return nil
    end
    local chosen = ToolValues.all(tool.name) or {}
    return Tools.preview(tool.name, catch, chosen :: { [string]: number | boolean | string })
end

-- A ghost's model can come from another mod, like the Wheel's tyre
-- from True Content. When that mod isn't loaded there's no ghost,
-- and we stop asking for it.
local missingModels: { [string]: boolean } = {}

local function drawGhost()
    local shape = ghostFor(currentTool())
    if not shape or missingModels[shape.model] then
        hideGhost()
        return
    end
    local rotation = shape.rotation or vector.zero
    if not (ghost and ghost:isValid() and ghostModel == shape.model) then
        hideGhost()
        local isMade, made = pcall(Models.preview, shape.model, shape.position, { rotation = rotation })
        if not isMade then
            missingModels[shape.model] = true
            return
        end
        made.seeThrough = GHOST_SEE_THROUGH
        ghost, ghostModel = made, shape.model
        return
    end
    ghost.position = shape.position
    ghost.rotation = rotation
end

-- ============================================================
-- 8. Every frame, while the tool gun is out
-- ============================================================
-- Drawing the tool gun starts the frames, and the first frame after
-- it's put away (or taken) hides the card, the lasso and the ghost and
-- stops them, so holding anything else costs nothing here.

local frameListener: Connection? = nil

local function everyFrame()
    if not LocalPlayer:isValid() then
        return -- Not in the game yet.
    end
    showTool()
    drawLasso()
    drawGhost()
    if not isHoldingToolGun() and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function followToolGun()
    if isHoldingToolGun() and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

Events.ActiveWeaponChanged:connect(function(player)
    if LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId then
        followToolGun()
    end
end)
Events.LocalPlayerSpawned:connect(followToolGun)
-- Joining, or this mod reloading, with the tool gun already out.
followToolGun()
