--!strict

-- ============================================================
-- The tool gun: cameras on your screen
-- ============================================================
-- While Camera holds a camera, its keys ask the server to change
-- it (server/modules/cameras.luau):
--
--   Page Up / Down     narrower (zoom in) or wider
--   Home               aim it from your view
--   End                focus on what it sees (Shift: all sharp)
--
-- Looking through cameras is your own game's alone, a camera rig
-- (Cameras.rig with `through`), so your body stays where it is and
-- nobody else's view changes:
--
--   N                  look through the camera you hold, or the
--                      first one, with Camera out (in a replay,
--                      with anything out); N again goes back to
--                      your own eyes, whatever you hold
--   Period / Comma     the next camera, or the one before. It
--                      cuts, or glides there over the time picked
--                      in the tool menu (rig:glideTo).
--
-- A card at the top names the camera for a few seconds after each
-- switch, then gets out of the shot. While Camera is out, every
-- camera shows lines for what it films.
-- ============================================================

local Shared = require("../../shared/tools")
local Pad = require("./pad")
local ToolGunFrames = require("./tool_gun_frames")
local Values = require("./tool_values")

local LINE: LineOptions = { width = 0.015, color = { r = 1, g = 0.45, b = 0.35, a = 1 } }
local PICKED_LINE: LineOptions = { width = 0.02, color = { r = 1, g = 0.85, b = 0.3, a = 1 } }
local VIEW_LENGTH = 0.6 -- meters
local WIDE_SHARE = 16 / 9 -- how much wider than high the view lines are
local CARD_SECONDS = 3
local GLIDES = { 0, 1, 2, 3, 5 } -- seconds, by the tool menu's choice
local FORWARD, UP, RIGHT = vector.create(0, 0, -1), vector.create(0, 1, 0), vector.create(1, 0, 0)

local function cameraAction(name: string, key: KeyName, label: string, button: ControllerButton?): InputAction
    local options: InputActionOptions = {
        keys = { key },
        buttons = if button then { button } else nil,
        title = `Camera: {label}`,
        category = "Tool gun",
    }
    return Input.action(`camera_{name}`, options)
end

local sharpening = cameraAction("sharp", "Shift", "hold with End to keep everything sharp")

-- ============================================================
-- 1. Which cameras there are
-- ============================================================
-- Any entity with `camera` settings is a camera, whoever placed
-- it. Entities.cameras() lists them, oldest first, without looking
-- at every other object in the world.

local known: { Entity } = {}

local function lookOver()
    known = Entities.cameras()
end

local function pickedCamera(): Entity?
    local picked = if LocalPlayer:isValid() then LocalPlayer:getEntity("toolPicked") else nil
    return if picked and picked.camera then picked else nil
end

-- ============================================================
-- 2. What each camera films
-- ============================================================
-- Lines from the lens to the four corners of its view, 0.6 m out,
-- and round them: wider for a wider lens.

local function drawView(camera: Entity, line: LineOptions)
    local lens = camera.camera
    local at = camera.position
    local high = math.tan(math.rad((lens and lens.fieldOfView or 70) / 2)) * VIEW_LENGTH
    local middle = at + camera:toWorldDirection(FORWARD) * VIEW_LENGTH
    local up = camera:toWorldDirection(UP) * high
    local across = camera:toWorldDirection(RIGHT) * high * WIDE_SHARE
    local corners = {
        middle - across + up,
        middle + across + up,
        middle + across - up,
        middle - across - up,
    }
    for index, corner in corners do
        Lines.draw(at, corner, line)
        Lines.draw(corner, corners[index % 4 + 1], line)
    end
end

-- ============================================================
-- 3. Looking through them
-- ============================================================

local view: CameraRig? = nil

local card = UI.panel({
    anchor = "top_center",
    offset = { x = 0, y = 32 },
    box = "card",
    gap = 2,
    clickThrough = true,
    visible = false,
})
local nameLabel = UI.label({ parent = card, text = "" })

local function placeOf(camera: Entity): number
    for index, other in known do
        if other.id == camera.id then
            return index
        end
    end
    return 0
end

local function showCard(camera: Entity)
    nameLabel.text = `Camera {placeOf(camera)} of {#known}`
    card:showFor(CARD_SECONDS)
end

local WATCHING = "tools:watching"

local function lookingThrough(): Entity?
    local rig = view
    if not (rig and rig:isValid()) then
        return nil
    end
    local camera = rig.through
    return if camera and camera:isValid() then camera else nil
end

-- While you look through a camera, each frame checks the view is
-- still there: another mod or the camera going away can end it. Not
-- looking through one, nothing runs.
local stopLooking: () -> ()
local lookListener: Connection? = nil
local function watchLook()
    if view and not lookingThrough() then
        stopLooking()
    end
end

local function lookThrough(camera: Entity, glideSeconds: number)
    lookOver()
    local rig = view
    if rig and rig:isValid() and glideSeconds > 0 then
        rig:glideTo(camera, glideSeconds)
    elseif rig and rig:isValid() then
        rig.through = camera
    else
        view = Cameras.rig({ layer = "tool", through = camera })
    end
    if not lookListener then
        lookListener = Events.Update:connect(watchLook)
    end
    showCard(camera)
end

function stopLooking()
    local rig = view
    if rig and rig:isValid() then
        rig:destroy()
    end
    view = nil
    card.visible = false
    if lookListener then
        lookListener:disconnect()
        lookListener = nil
    end
end

local function switchBy(steps: number)
    local camera = lookingThrough()
    lookOver()
    if not camera or #known == 0 then
        return
    end
    local place = (placeOf(camera) - 1 + steps) % #known + 1
    local glide = GLIDES[Values.get("Camera", "glide") or 1] or 0
    lookThrough(known[place], glide)
end

-- ============================================================
-- 4. Hooking it up
-- ============================================================
-- `isFilming` comes from client/tools.luau: true while the tool gun
-- is out with Camera picked.

local function ask(action: string, steps: number?)
    Net.send(Shared.CameraAct, { action = action, steps = steps or 0 })
end

-- On a controller: the D-pad zooms and switches cameras, LB with the
-- D-pad's left and right aims and focuses (modules/pad.luau), and the
-- right stick's click looks through.
local function start(isFilming: () -> boolean)
    local function isHolding(): boolean
        return isFilming() and pickedCamera() ~= nil
    end
    local function whenHolding(act: () -> ())
        return function()
            if isHolding() and not Pad.isLayering() then
                act()
            end
        end
    end
    cameraAction("zoom_in", "PageUp", "zoom in", "DpadUp").pressed:connect(whenHolding(function()
        ask("zoom", 1)
    end))
    cameraAction("zoom_out", "PageDown", "zoom out", "DpadDown").pressed:connect(whenHolding(function()
        ask("zoom", -1)
    end))
    local function aim()
        ask("aim")
    end
    local function focus()
        ask(if sharpening:isDown() then "unfocus" else "focus")
    end
    cameraAction("aim", "Home", "aim it from your view").pressed:connect(whenHolding(aim))
    cameraAction("focus", "End", "focus on what it sees").pressed:connect(whenHolding(focus))
    Pad.layered("camera_aim", "left", isHolding, aim)
    Pad.layered("camera_focus", "right", isHolding, focus)
    cameraAction("look", "N", "look through it, or back", "RightStick").pressed:connect(function()
        if lookingThrough() then
            stopLooking()
            return
        end
        lookOver()
        local camera = pickedCamera() or known[1]
        if (isFilming() or Session.isReplay()) and camera then
            lookThrough(camera, 0)
        end
    end)
    -- A camera's own key (server/modules/cameras.luau): the server says
    -- which camera to look through, in a value only you can see, and
    -- none when you let go. A camera you were shown another way stays.
    local watched: Entity? = nil
    local function follow(key: string)
        if key ~= WATCHING then
            return
        end
        local camera = LocalPlayer:getEntity(WATCHING)
        if camera then
            lookThrough(camera, 0)
        elseif watched and lookingThrough() == watched then
            stopLooking()
        end
        watched = camera
    end
    Events.LocalPlayerSpawned:once(function()
        LocalPlayer.valueChanged:connect(follow)
    end)
    cameraAction("next", "Period", "next camera", "DpadRight").pressed:connect(function()
        switchBy(1)
    end)
    cameraAction("previous", "Comma", "camera before", "DpadLeft").pressed:connect(function()
        switchBy(-1)
    end)
    -- The cameras' views are drawn while you film (tool_gun_frames).
    local function everyFrame()
        if not isFilming() then
            return
        end
        lookOver()
        local picked = pickedCamera()
        for _, camera in known do
            if camera:isValid() and camera.camera then
                drawView(camera, if picked and picked.id == camera.id then PICKED_LINE else LINE)
            end
        end
    end
    ToolGunFrames.whileOut(function()
        return Events.Update:connect(everyFrame)
    end)
end

return table.freeze({ start = start })
