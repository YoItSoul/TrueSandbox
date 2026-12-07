--!strict

-- ============================================================
-- The tool gun: Camera
-- ============================================================
-- Places film cameras and sets them up. A camera is an entity
-- with `camera` settings (entity.camera: field of view, focus,
-- blur), so anything can be one; this tool uses its own model.
--
--   Left click             -> a camera just in front of you,
--                             looking where you look. Click a
--                             camera instead to pick that one.
--   Page Up / Page Down    -> narrower (zoom in) or wider
--   Home                   -> aim it from your view: it moves
--                             in front of you and looks where
--                             you look
--   End                    -> focus on what's in the middle of
--                             its view; Shift + End keeps
--                             everything sharp again
--   N                      -> look through it (your game only:
--                             your body stays where it is)
--   Right click            -> let go
--
-- Every change goes on your undo list. Looking through cameras
-- and switching between them is your own game's business
-- (client/modules/camera_view.luau): it changes nothing here.
-- ============================================================

local Shared = require("../../shared/tools")
local PlayerSettings = require("./player_settings")
local KeyBinds = require("./key_binds")

-- ============================================================
-- 1. Settings and who holds what
-- ============================================================

local MODEL = "tool_camera"
local AHEAD = 0.7 -- meters in front of your eyes, so it's clear of your body
local ZOOM_STEP = 5 -- degrees of field of view per press
local NARROWEST, WIDEST = 10, 150
local FARTHEST_FOCUS = 200 -- meters a camera looks for something to focus on
local FORWARD = vector.create(0, 0, -1)

type Settings = { fieldOfView: number, shake: number, look: ScreenLook?, key: string, toggles: boolean }
type Held = { camera: ServerEntity }

local playerSettings = PlayerSettings.new(function(): Settings
    return { fieldOfView = 70, shake = 0, look = nil, key = "", toggles = false }
end)
local settingsOf = playerSettings.of
local heldByPlayer: { [string]: Held } = {}

-- Your game draws the picked camera's view lines, so it needs to
-- know which camera that is. Only you can see this value.
local function share(player: ServerPlayer)
    local held = heldByPlayer[player.matchId]
    player:setValue("toolPicked", if held then held.camera else nil, { visibleTo = "owner" })
end

-- ============================================================
-- 2. Undo
-- ============================================================
-- Before each change we note where the camera is, which way it
-- looks, and its settings; undoing puts them back. Placing a
-- camera is undone by removing it.

type Before = { position: vector, rotation: vector, lens: CameraLens? }

local function undoable(player: ServerPlayer, camera: ServerEntity, text: string, change: () -> ())
    local before: Before = {
        position = camera.position,
        rotation = camera.rotation,
        lens = camera.camera,
    }
    if not pcall(change) then
        return
    end
    Undo.add(player, {
        text = `Camera: {text}`,
        entities = { camera },
        undo = function()
            if camera:isValid() then
                camera.position = before.position
                camera.rotation = before.rotation
                camera.camera = before.lens
            end
        end,
    })
end

-- ============================================================
-- 3. Placing, picking, letting go
-- ============================================================

-- Which way to turn something so its front (-Z) points along
-- `look`: the same yaw and pitch a player's look has.
local function rotationFor(look: vector): vector
    local yaw = math.deg(math.atan2(-look.x, -look.z))
    local pitch = math.deg(math.asin(math.clamp(look.y, -1, 1)))
    return vector.create(pitch, yaw, 0)
end

local function letGo(player: ServerPlayer)
    if heldByPlayer[player.matchId] then
        heldByPlayer[player.matchId] = nil
        share(player)
    end
end

local function hold(player: ServerPlayer, camera: ServerEntity)
    heldByPlayer[player.matchId] = { camera = camera }
    share(player)
end

-- ============================================================
-- A camera's own key
-- ============================================================
-- A camera keeps the key its maker picked (its server-only values
-- KEY and TOGGLES), so it comes back from a save or a paste with it.
-- Its owner's key shows them the view through it, whatever they hold:
-- the server says which camera in WATCHING, a value only they see,
-- and their game looks through it (client/modules/camera_view.luau).
-- Letting go, or pressing again when the key toggles, says none. The
-- server decides: only the camera's owner's key works it, and nobody
-- is ever moved.

local KEY, TOGGLES, WATCHING = "tools:cameraKey", "tools:cameraToggles", "tools:watching"
local LONGEST_KEY = 32

local function watch(owner: ServerPlayer, camera: ServerEntity, isOn: boolean)
    local now = owner:getEntity(WATCHING)
    if isOn then
        owner:setValue(WATCHING, camera, { visibleTo = "owner" })
    elseif now == camera then
        owner:setValue(WATCHING, nil, { visibleTo = "owner" })
    end
end

local function bindCamera(camera: ServerEntity)
    local key = camera:getValue(KEY, "")
    local owner = camera.owner
    if key == "" or not owner then
        return
    end
    KeyBinds.bind(owner, key, camera:getValue(TOGGLES, false), function()
        return camera:isValid()
    end, function(isOn)
        watch(owner, camera, isOn)
    end)
end

-- New cameras, and ones back from a save or a paste.
Events.EntitySpawned:connect(function(entity)
    if entity.model == `tools:{MODEL}` then
        bindCamera(entity)
    end
end)

local function place(player: ServerPlayer)
    local look = player.lookDirection
    local settings = settingsOf(player)
    local camera = Entities.spawn(MODEL, player.eyePosition + look * AHEAD, {
        rotation = rotationFor(look),
        frozen = true,
        owner = player,
        values = { [KEY] = settings.key, [TOGGLES] = settings.toggles },
        camera = { fieldOfView = settingsOf(player).fieldOfView, shake = settingsOf(player).shake, look = settingsOf(player).look },
    })
    Undo.add(player, {
        text = "Camera",
        entities = { camera },
        undo = function()
            if camera:isValid() then
                camera:destroy()
            end
        end,
    })
    hold(player, camera)
end

-- A left click on a camera picks it, if you may change it (on
-- one you may not, nothing happens); anywhere else it places a new
-- camera. It says whether the click did something.
local function use(player: ServerPlayer, reach: number): boolean
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, {
        range = reach,
        ignore = { player },
    })
    local object = if hit then hit.entity else nil
    if object and object.camera then
        local isAllowed = object:allows(player)
        if isAllowed then
            hold(player, object)
        end
        return isAllowed
    end
    place(player)
    return true
end

-- ============================================================
-- 4. Aiming, zooming, focusing
-- ============================================================

local function aim(player: ServerPlayer, camera: ServerEntity)
    local look = player.lookDirection
    undoable(player, camera, "aim", function()
        camera.position = player.eyePosition + look * AHEAD
        camera.rotation = rotationFor(look)
    end)
end

-- The camera's settings as a table we can change, with the
-- game's starting values filled in.
-- A camera's look (the layers drawn while you look through it) is
-- carried through every change, so zooming never takes it off.
type Lens = { fieldOfView: number, focus: number?, blur: number, look: ScreenLook?, shake: number? }

local function lensOf(camera: ServerEntity): Lens
    local now: CameraLens = camera.camera or {}
    return { fieldOfView = now.fieldOfView or 70, focus = now.focus, blur = now.blur or 0.1, look = now.look, shake = now.shake }
end

local function zoom(player: ServerPlayer, camera: ServerEntity, steps: number)
    undoable(player, camera, "zoom", function()
        local lens = lensOf(camera)
        lens.fieldOfView = math.clamp(lens.fieldOfView - steps * ZOOM_STEP, NARROWEST, WIDEST)
        camera.camera = lens
    end)
end

-- Focus on whatever is in the middle of the camera's view, as
-- far as it is; with nothing there, everything stays sharp.
local function focus(player: ServerPlayer, camera: ServerEntity)
    local at = camera.position
    local hit = Physics.raycast(at, camera:toWorldDirection(FORWARD), {
        range = FARTHEST_FOCUS,
        ignore = { camera },
    })
    undoable(player, camera, "focus", function()
        local lens = lensOf(camera)
        lens.focus = if hit then math.max(vector.magnitude(hit.point - at), 0.1) else nil
        camera.camera = lens
    end)
end

local function unfocus(player: ServerPlayer, camera: ServerEntity)
    undoable(player, camera, "no focus", function()
        local lens = lensOf(camera)
        lens.focus = nil
        camera.camera = lens
    end)
end

type Request = { action: string, steps: number }

local ACTIONS: { [string]: (ServerPlayer, ServerEntity, Request) -> () } = {
    aim = function(player, camera)
        aim(player, camera)
    end,
    zoom = function(player, camera, request)
        if request.steps == 1 or request.steps == -1 then
            zoom(player, camera, request.steps)
        end
    end,
    focus = function(player, camera)
        focus(player, camera)
    end,
    unfocus = function(player, camera)
        unfocus(player, camera)
    end,
}

-- The camera must still be there, still a camera, and still yours
-- to change (someone may have taken it away from you since).
Net.listen(Shared.CameraAct, function(player, request)
    local held = heldByPlayer[player.matchId]
    local doThis = ACTIONS[request.action]
    if not (held and doThis) then
        return
    end
    local camera = held.camera
    if not (camera:isValid() and camera.camera and camera:allows(player)) then
        letGo(player)
        return
    end
    doThis(player, camera, request)
end)

-- The card's look sliders as a camera's look (Looks.set's layers),
-- or nil when every one is where it starts.
local BARS = { 0, 1.85, 2.39 }

local function lookOf(picked: any): ScreenLook?
    local function number(value: any, low: number, high: number, start: number): number
        return if type(value) == "number" and value == value then math.clamp(value, low, high) else start
    end
    local warmth = number(picked.warmth, -1, 1, 0)
    local look: ScreenLook = {
        exposure = number(picked.exposure, -2, 2, 0),
        contrast = number(picked.contrast, 0.5, 1.5, 1),
        saturation = number(picked.saturation, 0, 2, 1),
        tint = { r = 1 - math.max(0, -warmth) * 0.25, g = 1 - math.abs(warmth) * 0.05, b = 1 - math.max(0, warmth) * 0.25 },
        vignette = number(picked.vignette, 0, 1, 0),
        grain = number(picked.grain, 0, 1, 0),
        bloom = number(picked.bloom, 0, 1, 0),
        letterbox = BARS[math.clamp(math.round(number(picked.bars, 1, 3, 1)), 1, 3)],
    }
    local isPlain = look.exposure == 0 and look.contrast == 1 and look.saturation == 1 and warmth == 0
        and look.vignette == 0 and look.grain == 0 and look.bloom == 0 and look.letterbox == 0
    return if isPlain then nil else look
end

-- Two looks the same, so moving another slider doesn't touch them.
local function sameLook(a: ScreenLook?, b: ScreenLook?): boolean
    if a == nil or b == nil then
        return a == b
    end
    return Json.encode(a :: any) == Json.encode(b :: any)
end

-- The tool card's settings: for new cameras, and the shake and the
-- look go on the camera you hold too, each one step on your undo list.
Net.listen(Shared.CameraSettings, function(player, picked)
    local settings = settingsOf(player)
    settings.fieldOfView = math.clamp(picked.fieldOfView, NARROWEST, WIDEST)
    local key = picked.key
    settings.key = if type(key) == "string" and #key <= LONGEST_KEY then key else ""
    settings.toggles = picked.toggles == true
    local asked = picked.shake
    local shake = if asked and asked == asked then math.clamp(asked, 0, 1) else settings.shake
    local look = lookOf(picked)
    local held = heldByPlayer[player.matchId]
    local camera = if held and held.camera:isValid() and held.camera:allows(player) then held.camera else nil
    if camera and shake ~= settings.shake then
        undoable(player, camera, "shake", function()
            local lens = lensOf(camera)
            lens.shake = shake
            camera.camera = lens
        end)
    end
    if camera and not sameLook(look, settings.look) then
        undoable(player, camera, "look", function()
            local lens = lensOf(camera)
            lens.look = look
            camera.camera = lens
        end)
    end
    settings.shake = shake
    settings.look = look
end)

Events.PlayerLeft:connect(function(player)
    heldByPlayer[player.matchId] = nil
end)

-- ============================================================
-- Share codes (server/modules/sharing.luau)
-- ============================================================
-- A camera code is the held camera's whole setup: its field of view,
-- focus, blur, shake, and look. Putting one on goes through the
-- engine's own checks of every number, as one step on your undo list.
local function heldCamera(player: ServerPlayer): ServerEntity?
    local held = heldByPlayer[player.matchId]
    local camera = if held then held.camera else nil
    return if camera and camera:isValid() and camera.camera and camera:allows(player) then camera else nil
end

local function codeOf(player: ServerPlayer): JsonValue?
    local camera = heldCamera(player)
    local lens = if camera then camera.camera else nil
    return if lens then { lens = lens :: any } else nil
end

local function putCode(player: ServerPlayer, data: any): string?
    local camera = heldCamera(player)
    if not camera then
        return "Hold a camera with Camera first: click one to pick it."
    end
    if type(data.lens) ~= "table" then
        return "That camera code has no setup in it."
    end
    local isPut = false
    undoable(player, camera, "pasted setup", function()
        camera.camera = data.lens
        isPut = true
    end)
    return if isPut then nil else "That camera code has a setting this game doesn't take."
end

return table.freeze({
    use = use,
    letGo = letGo,
    codeOf = codeOf,
    putCode = putCode,
})
