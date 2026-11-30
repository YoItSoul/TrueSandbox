--!strict

-- ============================================================
-- Vehicles: changing seats, the camera, and why a seat said no
-- ============================================================
-- Use (E) gets you into the vehicle you're looking at, or out of the
-- one you're in; the server handles that (see server/vehicles.luau).
-- The number keys change seats.
-- While you ride, the camera circles the vehicle with your mouse: a
-- camera rig on the "tool" layer that follows the vehicle and turns
-- with your look (turnWith = "look"), so it sits behind where you
-- look, a little above. The engine moves it every frame, eased, and
-- stops it in front of walls. Your look turns with the vehicle, so
-- with the mouse still it stays behind as you drive. Crouch (Ctrl)
-- switches to your own eyes in the seat and back. While you ride, a
-- card at the bottom of the screen says what your keys do.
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
-- The number keys ask the server for that seat (seat 1 is usually the
-- driver's). We only ask for a seat the vehicle has and that isn't
-- yours already. Whether you may move is the server's call alone: the
-- game mode may have turned seat switching off, a mod may keep you out
-- of that seat, or someone may have just sat there.

Events.KeyPressed:connect(function(key)
    local seat = tonumber(key)
    local vehicle = if LocalPlayer:isValid() then LocalPlayer.seat else nil
    if seat and vehicle and vehicle.seats[seat] and LocalPlayer.seatNumber ~= seat then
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

Input.action("crouch").pressed:connect(function()
    if LocalPlayer:isValid() and LocalPlayer.seat then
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
-- 4. What your keys do
-- ============================================================
-- While you ride, the same light card as the hand's and the tool
-- gun's, in the same place, says what your keys do, a short line
-- for each: the driver's pedals and steering, the brake and low
-- gear, then getting out and the camera, and seats. The keys are
-- the ones the player picked in the settings window, and on a
-- controller they're its buttons and sticks ("Left stick: drive
-- and steer"). The number keys aren't an action, so the seats line
-- only shows on a keyboard. With hints off in the game's settings
-- there's no card.

local MOVE_FORWARD, MOVE_BACK = Input.action("move_forward"), Input.action("move_back")
local MOVE_LEFT, MOVE_RIGHT = Input.action("move_left"), Input.action("move_right")
local JUMP, RUN = Input.action("jump"), Input.action("run")
local USE, CROUCH = Input.action("use"), Input.action("crouch")

-- An action's keyText is what to call its key: "W", "Space", or a
-- controller's "Left stick" or "A". It's nil when the action has no
-- key there; then the action says what it is instead.
local SPOKEN_NAMES = {
    move_forward = "Move forward",
    move_back = "Move back",
    move_left = "Move left",
    move_right = "Move right",
    jump = "Jump",
    run = "Run",
    use = "Use",
    crouch = "Crouch",
}

local function keyWord(action: InputAction): string
    return action.keyText or SPOKEN_NAMES[action.name] or action.name
end

-- Two keys that do the same, like a stick's up and down, are
-- named once.
local function keyPair(first: string, second: string): string
    return if first == second then first else `{first}/{second}`
end

-- On a controller the four move keys are one stick, so it says so
-- once.
local function drivingKeys(): string
    local forward, back = keyWord(MOVE_FORWARD), keyWord(MOVE_BACK)
    local left, right = keyWord(MOVE_LEFT), keyWord(MOVE_RIGHT)
    local pedals = if forward == back and back == left and left == right
        then `{forward}: drive and steer`
        else `{keyPair(forward, back)}: drive, {keyPair(left, right)}: steer`
    return `{pedals}\n{keyWord(JUMP)}: brake, hold {keyWord(RUN)}: low gear`
end

local function ridingKeys(vehicle: Entity): string
    local camera = if inFirstPerson then "chase camera" else "your own eyes"
    local keys = `{keyWord(USE)}: get out, {keyWord(CROUCH)}: {camera}`
    local seats = #vehicle.seats
    if seats > 1 and Input.lastDevice() == "keyboard_mouse" then
        keys ..= `\n1-{seats}: change seat`
    end
    return keys
end

local keysCard = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = -32 },
    box = "card",
    gap = 2,
    clickThrough = true,
    visible = false,
})
local keysTitle = UI.label({ parent = keysCard, text = "" })
local keysText = UI.label({ parent = keysCard, text = "", role = "small" })

-- The words only change when what they say does: the seat, the
-- camera, the player's keys or controller, or hints going on or off.
-- shownFor is "" while there's no card, and nil when it has to be
-- worked out again.
local showsHints = Accessibility.current().hints
local shownFor: string? = nil

Events.SettingsClosed:connect(function()
    showsHints = Accessibility.current().hints
    shownFor = nil
end)
Events.InputDeviceChanged:connect(function()
    shownFor = nil
end)

Events.Update:connect(function()
    local vehicle = if LocalPlayer:isValid() then LocalPlayer.seat else nil
    local seat = LocalPlayer:isValid() and LocalPlayer.seatNumber or 0
    local now = if vehicle and showsHints then `{vehicle.id}|{seat}|{inFirstPerson}` else ""
    if now == shownFor then
        return
    end
    shownFor = now
    keysCard.visible = now ~= ""
    if not vehicle or now == "" then
        return
    end
    local isDriving = vehicle.seats[seat] ~= nil and vehicle.seats[seat].drives
    keysTitle.text = if isDriving then "You're driving" else `You're in seat {seat}`
    keysText.text = if isDriving
        then drivingKeys() .. "\n" .. ridingKeys(vehicle)
        else ridingKeys(vehicle)
end)
