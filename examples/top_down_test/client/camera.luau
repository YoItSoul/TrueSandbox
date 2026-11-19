--!strict

-- ============================================================
-- The top-down camera
-- ============================================================
-- One camera rig on the "mode" layer, looking almost straight down
-- at the player. The engine moves it every frame, eased, from where
-- the player really is between physics ticks, the same way at any
-- frame rate. Nothing here runs per frame.
--   * movement = "camera": W walks up the screen.
--   * aim = "cursor": the character faces the mouse pointer, or where
--     the right stick points on a controller, and shoots that way.
--     The server is sent that aim like any look, and checks it.
--   * hearAt = "character": gunshots are heard where you stand.
-- ============================================================

local ZOOM_STEP = 2

local rig = Cameras.rig({
    yaw = 0,
    pitch = -72,
    distance = 20,
    fieldOfView = 50,
    zoomMin = 12,
    zoomMax = 34,
    offset = vector.create(0, 0.5, 0),
    smoothSeconds = 0.15,
    movement = "camera",
    aim = "cursor",
    hearAt = "character",
})

Input.action("top_down_zoom_in", { keys = { "WheelUp" }, label = "Zoom in", category = "Top-Down Test" }).pressed:connect(function()
    rig.zoom -= ZOOM_STEP
end)
Input.action("top_down_zoom_out", { keys = { "WheelDown" }, label = "Zoom out", category = "Top-Down Test" }).pressed:connect(function()
    rig.zoom += ZOOM_STEP
end)

-- Base's crosshair belongs to first person; here the pointer aims.
Messages.post("base:hud", { crosshair = false })
