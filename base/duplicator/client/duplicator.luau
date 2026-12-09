--!strict

-- ============================================================
-- The duplicator, on your game
-- ============================================================
-- The server does the copying and pasting (server/duplicator.luau).
-- Your game shows what's going on and keeps your files:
--
--   modules/tool.luau     talking to the tool gun (Messages)
--   modules/ghost.luau    the ghost of your copy where you aim
--   modules/files.luau    your files, in Storage on your computer
--   modules/panel.luau    the duplicator's panel in the spawn menu
--
-- and, here, the keys that turn and raise a paste, and the bar that
-- shows how far a paste, a save, or an open has got.
-- ============================================================

local Shared = require("../shared/duplicator")
local Tool = require("./modules/tool")
local Ghost = require("./modules/ghost")
local Panel = require("./modules/panel")
local Files = require("./modules/files")

-- ============================================================
-- 1. What you copied
-- ============================================================

Net.listen(Shared.Copied, function(copy)
    Ghost.setCopy(copy.models, copy.offsets, copy.rotations, copy.origin)
    Ghost.outline(copy.things)
    Panel.setCopy(copy.name, #copy.models, copy.joints)
end)

-- ============================================================
-- 2. Turning and raising
-- ============================================================
-- Hold the middle mouse button and move the mouse to turn the paste
-- (Shift snaps it to 45°): the view holds still meanwhile
-- (Input.holdLook), and the turn it would have made turns the paste.
-- The wheel raises and lowers it; the server stops the wheel changing
-- weapons while the duplicator is out (Shared.Holding). Comma and
-- Period turn it 15°, and Page Up and Page Down raise it too. On a
-- controller, hold LB (the tool gun's second D-pad set) and the D-pad
-- does the same. Each one changes the tool's own setting, so the panel
-- and the paste agree.

local TURN_STEP = 15
local SNAP_STEP = 45
local HEIGHT_STEP = 0.25
local LOWEST, HIGHEST = -5, 10

local turnLeft = Input.action("duplicator_turn_left", { keys = { "Comma" }, title = "Duplicator: turn the paste left", category = "Tool gun" })
local turnRight = Input.action("duplicator_turn_right", { keys = { "Period" }, title = "Duplicator: turn the paste right", category = "Tool gun" })
local raise = Input.action("duplicator_raise", { keys = { "PageUp" }, title = "Duplicator: raise the paste", category = "Tool gun" })
local lower = Input.action("duplicator_lower", { keys = { "PageDown" }, title = "Duplicator: lower the paste", category = "Tool gun" })
local snap = Input.action("duplicator_snap", { keys = { "Shift" }, title = "Duplicator: hold to turn 45° at a time", category = "Tool gun" })
local turnHold = Input.action("duplicator_turn_hold", { keys = { "MouseMiddle" }, title = "Duplicator: hold and move the mouse to turn the paste", category = "Tool gun" })
local wheelUp = Input.action("duplicator_wheel_up", { keys = { "WheelUp" }, title = "Duplicator: raise the paste (wheel)", category = "Tool gun" })
local wheelDown = Input.action("duplicator_wheel_down", { keys = { "WheelDown" }, title = "Duplicator: lower the paste (wheel)", category = "Tool gun" })

-- -180 to 180, going round past either end.
local function wrapped(angle: number): number
    local turned = (angle + 180) % 360 - 180
    return if turned == -180 and angle > 0 then 180 else turned
end

local function turn(side: number)
    local step = if snap:isDown() then SNAP_STEP else TURN_STEP
    local now = Tool.get("turn", 0)
    local next = if step == SNAP_STEP then (math.floor(now / step + 0.5) + side) * step else now + side * step
    Tool.set("turn", wrapped(next))
end

local function rise(side: number)
    Tool.set("height", math.clamp(Tool.get("height", 0) + side * HEIGHT_STEP, LOWEST, HIGHEST))
end

local function whileOut(act: () -> ()): () -> ()
    return function()
        if Tool.isOut() then
            act()
        end
    end
end

wheelUp.pressed:connect(whileOut(function()
    rise(1)
end))
wheelDown.pressed:connect(whileOut(function()
    rise(-1)
end))

-- Turning with the mouse: `spun` is the turn so far, in degrees, and
-- the setting follows it, whole degrees or 45° steps with Shift.
local isTurning = false
local spun = 0

turnHold.pressed:connect(whileOut(function()
    isTurning = true
    spun = Tool.get("turn", 0)
    Input.holdLook(true)
end))

local function stopTurning()
    if isTurning then
        isTurning = false
        Input.holdLook(false)
    end
end

turnHold.released:connect(stopTurning)

Events.HeldLookMoved:connect(function(right: number, _up: number)
    if not isTurning then
        return
    end
    spun = wrapped(spun - right)
    local step = if snap:isDown() then SNAP_STEP else 1
    Tool.set("turn", wrapped(math.floor(spun / step + 0.5) * step))
end)

turnLeft.pressed:connect(whileOut(function()
    turn(-1)
end))
turnRight.pressed:connect(whileOut(function()
    turn(1)
end))
raise.pressed:connect(whileOut(function()
    rise(1)
end))
lower.pressed:connect(whileOut(function()
    rise(-1)
end))

-- The tool gun makes LB and the D-pad's second set; we find them by
-- name once it has (Input.getAction), and act only while LB is held.
local PAD: { [string]: () -> () } = {
    tool_pad_left = function()
        turn(-1)
    end,
    tool_pad_right = function()
        turn(1)
    end,
    tool_pad_up = function()
        rise(1)
    end,
    tool_pad_down = function()
        rise(-1)
    end,
}

local padBound = false
local function bindPad()
    local layer = Input.getAction("tool_pad_layer")
    if padBound or not layer then
        return
    end
    padBound = true
    for name, act in PAD do
        local action = Input.getAction(name)
        if action then
            action.pressed:connect(whileOut(function()
                if layer:isDown() then
                    act()
                end
            end))
        end
    end
end

-- Other mods on your game can save, open, and share files without the
-- panel:
--
--   Messages.post("duplicator:save")                     saves your copy
--   Messages.post("duplicator:open", { name = "Tower" })   opens your newest
--                                      file of that name, or without a
--                                      name, your newest file; with
--                                      public = true, the server's
--   Messages.post("duplicator:share", { name = "Tower" })  shares it to Public
--   Messages.post("duplicator:delete", { name = "Tower" }) deletes it (with
--                                      public = true, the server's, if
--                                      you may)
Messages.listen("duplicator:save", function()
    Net.send(Shared.SaveAsked, {})
end)

local function wanted(data: JsonValue?): (string?, boolean)
    local asked = if type(data) == "table" then data :: any else {}
    return if type(asked.name) == "string" then asked.name else nil, asked.public == true
end

Messages.listen("duplicator:open", function(data: JsonValue?, _from: string)
    local name, isPublic = wanted(data)
    local files: { any } = if isPublic then Files.public() else Files.all()
    for _, file in files do
        if name == nil or file.name == name then
            if isPublic then
                Files.openPublic(file.id)
            else
                Files.open(file.id)
            end
            return
        end
    end
    Toasts.show("There's no file like that.")
end)

Messages.listen("duplicator:delete", function(data: JsonValue?, _from: string)
    local name, isPublic = wanted(data)
    local files: { any } = if isPublic then Files.public() else Files.all()
    for _, file in files do
        if name == nil or file.name == name then
            if isPublic then
                Files.deletePublic(file.id)
            else
                Files.delete(file.id)
            end
            return
        end
    end
end)

Messages.listen("duplicator:share", function(data: JsonValue?, _from: string)
    local name = wanted(data)
    for _, entry in Files.all() do
        if name == nil or entry.name == name then
            Files.share(entry.id)
            return
        end
    end
    Toasts.show("There's no file like that.")
end)

-- ============================================================
-- 3. Progress
-- ============================================================

local BAR_WIDTH = 240
local SHOWN_AFTER = 1 -- seconds the bar stays once it's done

local progress = UI.panel({ anchor = "bottom_center", offset = { x = 0, y = -140 }, box = "card", visible = false })
local said = UI.label({ parent = progress, text = "" })
local bar = UI.bar({ parent = progress, value = 0, max = 1, width = BAR_WIDTH })
-- Each stage counts up, so a bar that's done hides only if no newer
-- stage came after it.
local stages = 0

Net.listen(Shared.Progress, function(stage)
    local share: number = stage.share
    said.text = if stage.done then `{stage.label}: done` else `{stage.label} {math.floor(share * 100)}%`
    bar.value = share
    progress.visible = true
    stages += 1
    local thisStage = stages
    if stage.done then
        Timers.after(SHOWN_AFTER, function()
            if stages == thisStage then
                progress.visible = false
            end
        end)
    end
end)

-- The frames run only while the tool gun is out, since the
-- duplicator may be picked or unpicked while it is. The first frame
-- after it's put away tells the server and stops them.
local wasOut = false
local frameListener: Connection? = nil

local function everyFrame()
    bindPad()
    local isOut = Tool.isOut()
    if isOut ~= wasOut then
        wasOut = isOut
        Net.send(Shared.Holding, { isOut = isOut })
    end
    if not isOut then
        stopTurning()
    end
    if not Tool.isGunOut() and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function followToolGun()
    if Tool.isGunOut() and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

Events.ActiveWeaponChanged:connect(function(player)
    if LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId then
        followToolGun()
    end
end)
Events.LocalPlayerSpawned:connect(followToolGun)
followToolGun()

return {}
