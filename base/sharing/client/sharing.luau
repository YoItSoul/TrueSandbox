--!strict

-- ============================================================
-- Sharing: what you see
-- ============================================================
-- Right-click a name on the scoreboard: "Share my things" lets
-- that player grab, tool, and remove what you made, and "Stop
-- sharing my things" takes it back. Look at someone else's thing
-- and a line under the crosshair says whose it is.
-- ============================================================

local Shared = require("../shared/sharing")

local SHARE = "Share my things"
local STOP = "Stop sharing my things"

local function sharingWith(): { string }
    return if LocalPlayer:isValid() then LocalPlayer:getValue(Shared.SHARING_WITH, {}) else {}
end

-- The menu item reads Stop for the players you already share with.
local function offer()
    local labels = {}
    for _, matchId in sharingWith() do
        labels[matchId] = STOP
    end
    local action = { id = "sharing_toggle", label = SHARE, labels = labels }
    Messages.post("scoreboard:add_action", action)
end

Messages.listen("scoreboard:action", function(data: any)
    if type(data) == "table" and data.id == "sharing_toggle" and type(data.matchId) == "string" then
        local isShared = table.find(sharingWith(), data.matchId) ~= nil
        Net.send(Shared.Share, { matchId = data.matchId, isShared = not isShared })
    end
end)

-- The server changes who you share with (a player value), so the
-- menu item is offered again whenever it does. Your player only
-- exists once you spawn, so we start listening then.
local isListening = false
local function listenToSharing()
    if LocalPlayer:isValid() and not isListening then
        isListening = true
        LocalPlayer.valueChanged:connect(function(key)
            if key == Shared.SHARING_WITH then
                offer()
            end
        end)
    end
    offer()
end
listenToSharing()
Events.LocalPlayerSpawned:connect(listenToSharing)

-- ============================================================
-- Whose is that?
-- ============================================================

-- A short line under the crosshair, in the theme's small text
-- (22 pixels) and main text color.

local REACH = 40 -- As far as the tool gun reaches.
local LINE_WIDTH = 400

local theme = UI.getTheme()
local whose = UI.label({
    text = "",
    anchor = "center",
    offset = { x = 0, y = theme.sizes.gapGiant },
    width = LINE_WIDTH,
    align = "center",
    role = "small",
    color = theme.colors.text,
    visible = false,
})

-- What you look at is checked ten times a second, which is quick
-- enough for a line to read and costs a tenth of checking every
-- frame. Dying or a menu freeing the mouse hides it at once.
local LOOK_EVERY = 0.1

local function showWhose()
    local owner: Player? = nil
    if LocalPlayer.isAlive and not Input.isMouseFree() then
        local hit = Physics.raycast(
            LocalPlayer.eyePosition,
            LocalPlayer.lookDirection,
            { range = REACH, ignore = { LocalPlayer } }
        )
        owner = if hit and hit.entity then hit.entity.owner else nil
    end
    local isOthers = owner ~= nil and owner.matchId ~= LocalPlayer.matchId
    whose.visible = isOthers
    if owner and isOthers then
        whose.text = `{owner.shownName}'s`
    end
end

Timers.every(LOOK_EVERY, showWhose)
Events.MouseFreeChanged:connect(showWhose)
Events.LocalPlayerDied:connect(showWhose)
