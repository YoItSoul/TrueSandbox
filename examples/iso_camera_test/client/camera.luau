--!strict

-- ============================================================
-- The isometric camera
-- ============================================================
-- One camera rig on the "mode" layer, made once. The engine moves it
-- every frame, from where the player really is between physics
-- ticks, so it never jitters and moves the same at any frame rate.
-- Nothing in this file runs per frame: the keys only change the
-- rig's yaw and zoom, and the rig eases there by itself.
--
-- What the rig decides besides where the camera is:
--   * movement = "camera": W walks up the screen, whichever way the
--     view is turned.
--   * aim = "cursor": the character faces the mouse pointer (or the
--     right stick on a controller), and the server is told, the same
--     way it's told where you look in first person.
--   * hearAt = "character": sounds are heard where the character
--     stands, not 40 meters up where the camera is.
--   * fadeWalls and roofTag: walls between the camera and you fade,
--     and the roof you stand under hides.
-- ============================================================

local Iso = require("../shared/iso")

-- True isometric: looking down at about 35.26 degrees, turned 45.
local ISOMETRIC_PITCH = -35.26
local TURN_STEP = 90
local ZOOM_STEP = 2

local rig = Cameras.rig({
    projection = "orthographic",
    size = 14,
    zoomMin = 8,
    zoomMax = 26,
    yaw = 45,
    pitch = ISOMETRIC_PITCH,
    distance = 40,
    offset = vector.create(0, 0.5, 0),
    smoothSeconds = 0.25,
    movement = "camera",
    aim = "cursor",
    hearAt = "character",
    fadeWalls = true,
    roofTag = Iso.ROOF_TAG,
})

-- ============================================================
-- Keys
-- ============================================================
-- Q and E turn the view (the bumpers on a controller), the wheel
-- zooms. Players can move every one of these in the settings window.
-- E is usually "use", so this mode moves use to F while it's played.

Input.setDefaultKeys("use", { keys = { "F" } })

Input.action("iso_turn_left", { keys = { "Q" }, buttons = { "LeftShoulder" }, label = "Turn the view left", category = "Iso Camera Test" }).pressed:connect(function()
    rig.yaw -= TURN_STEP
end)
Input.action("iso_turn_right", { keys = { "E" }, buttons = { "RightShoulder" }, label = "Turn the view right", category = "Iso Camera Test" }).pressed:connect(function()
    rig.yaw += TURN_STEP
end)
Input.action("iso_zoom_in", { keys = { "WheelUp" }, label = "Zoom in", category = "Iso Camera Test" }).pressed:connect(function()
    rig.zoom -= ZOOM_STEP
end)
Input.action("iso_zoom_out", { keys = { "WheelDown" }, label = "Zoom out", category = "Iso Camera Test" }).pressed:connect(function()
    rig.zoom += ZOOM_STEP
end)

-- Base's crosshair belongs to first person; here the pointer aims.
Messages.post("base:hud", { crosshair = false })
