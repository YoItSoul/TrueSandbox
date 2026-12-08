--!strict

-- ============================================================
-- Vehicles: changing seats, the camera, and why a seat said no
-- ============================================================
-- Use (E) gets you into the vehicle you're looking at, or out of the
-- one you're in; the server handles that (see server/vehicles.luau).
-- Crouch (Ctrl) and a seat's number change seats; the number keys on
-- their own still change weapons, so passengers keep theirs.
-- While you ride, the camera circles the vehicle with your mouse: a
-- camera rig on the "tool" layer that follows the vehicle and turns
-- with your look (turnWith = "look"), so it sits behind where you
-- look, a little above. The engine moves it every frame, eased, and
-- stops it in front of walls. Your look turns with the vehicle, so
-- with the mouse still it stays behind as you drive. Tapping crouch
-- (Ctrl) on its own switches to your own eyes in the seat and back.
-- Holding the horn key (J, or the right stick on a controller)
-- sounds the horn.
-- ============================================================

local Shared = require("../shared/vehicles")

-- Where the camera sits: 9 m behind your look, aiming 2 m above the
-- vehicle's middle, catching up in about a third of a second.
local CHASE = table.freeze({
    layer = "tool",
    offset = vector.create(0, 2, 0),
    distance = 9,
    pitch = 0,
    turnWith = "look",
    smoothSeconds = 0.3,
    collide = true,
} :: CameraRigOptions)

-- ============================================================
-- 1. Changing seats
-- ============================================================
-- Holding crouch (Ctrl), a number key asks the server for that seat
-- (seat 1 is usually the driver's). Without crouch, the number keys are
-- the weapon keys as always: while you sit, the game leaves a number
-- pressed with crouch held to us and picks no weapon with it. We only
-- ask for a seat the vehicle has and that isn't yours already. Whether
-- you may move is the server's call alone: the game mode may have
-- turned seat switching off, a mod may keep you out of that seat, or
-- someone may have just sat there.

local crouch = Input.action("crouch")
local pickedSeat = false -- Whether a number went with this press of crouch.

Events.KeyPressed:connect(function(key)
    local seat = tonumber(key)
    local vehicle = if LocalPlayer:isValid() then LocalPlayer.seat else nil
    if not seat or not vehicle or not crouch:isDown() then
        return
    end
    pickedSeat = true
    if vehicle.seats[seat] and LocalPlayer.seatNumber ~= seat then
        Net.send(Shared.ChangeSeat, { seat = seat })
    end
end)

-- ============================================================
-- 2. Why you didn't get that seat
-- ============================================================
-- When a mod keeps you out of a seat, getting in or changing seats, the
-- server sends its reason, and a small card low in the middle of the
-- screen shows it for a few seconds. It
-- lets the pointer through (clickThrough), so it never blocks a click.
-- A newer reason takes the old one's place. Timers count the game's
-- own time, so the card stays up just as long at any frame rate.

local SHOWN_SECONDS = 4
local NOTE_WIDTH = 560
local FROM_BOTTOM = -140

local sizes = UI.getTheme().sizes
local note = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = FROM_BOTTOM },
    width = NOTE_WIDTH,
    box = "card",
    visible = false,
    clickThrough = true,
})
local noteText = UI.label({
    parent = note,
    text = "",
    align = "center",
    width = NOTE_WIDTH - 2 * sizes.gapMedium,
})
local hiding: Connection? = nil

Net.listen(Shared.SeatRefused, function(refused)
    noteText.text = refused.reason
    note.visible = true
    if hiding then
        hiding:disconnect()
    end
    hiding = Timers.after(SHOWN_SECONDS, function()
        note.visible = false
        hiding = nil
    end)
end)

-- ============================================================
-- 3. The camera
-- ============================================================

local chase: CameraRig? = nil
local inFirstPerson = false

-- Crouch switches the camera when it's let go without a seat's number,
-- so changing seats leaves the camera as it was.
crouch.pressed:connect(function()
    pickedSeat = false
end)

crouch.released:connect(function()
    if LocalPlayer:isValid() and LocalPlayer.seat and not pickedSeat then
        inFirstPerson = not inFirstPerson
    end
end)

-- Only whether you ride, and in what, decides the rig: the engine
-- does the following.
Events.Update:connect(function()
    local vehicle = if LocalPlayer:isValid() then LocalPlayer.seat else nil
    if not vehicle or inFirstPerson then
        if chase then
            chase:destroy()
            chase = nil
        end
        return
    end
    if not chase then
        chase = Cameras.rig(CHASE)
    end
    local rig = chase :: CameraRig
    if rig.follow ~= vehicle then
        rig.follow = vehicle
    end
end)

-- ============================================================
-- 4. The horn
-- ============================================================
-- An action of our own, so players can move it in their key settings.
-- Pressing it in a vehicle asks the server to sound the horn, and
-- letting go asks it to stop; the server plays it from the vehicle,
-- so everyone near hears it, and only a driver's horn sounds. We only
-- say "stop" after a "start", so walking around pressing it sends
-- nothing.

local horn = Input.action("vehicles_horn", {
    keys = { "J" },
    buttons = { "RightStick" },
    title = "Horn",
    category = "Vehicles",
})
local isHonking = false

horn.pressed:connect(function()
    if LocalPlayer:isValid() and LocalPlayer.seat then
        isHonking = true
        Net.send(Shared.Horn, { down = true })
    end
end)

horn.released:connect(function()
    if isHonking then
        isHonking = false
        Net.send(Shared.Horn, { down = false })
    end
end)
