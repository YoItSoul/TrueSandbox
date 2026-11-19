--!strict

-- ============================================================
-- Traitor: the traitors' radio
-- ============================================================
-- Hold X (change it in the settings window) to talk to the other
-- traitors only. The server checks you really are one. With toggle
-- talk on in the game's settings, X starts talking and X again stops.
--
-- It's X, not B, because B is the fire mode key in most shooters
-- (and in this game), so talking on the radio would switch your
-- gun from automatic to single shots. X sits between C (the gear
-- shop) and V (talking to everyone nearby).

local Shared = require("../shared/traitor")
local RoleColors = require("./modules/role_colors")

local radio = Input.action("traitor_radio", {
    keys = { "X" },
    label = "Traitor radio",
    category = "Traitor",
    pushToTalk = true,
})

-- While it's on, a light card beside your role card (client/role.luau)
-- says so, in the traitors' color for words; the words say it too.
local ROLE_CARD_RIGHT = 32 + 420 + 12
local sign = UI.panel({
    anchor = "bottom_left",
    offset = { x = ROLE_CARD_RIGHT, y = -116 },
    box = "card",
    clickThrough = true,
    visible = false,
})
local words = UI.label({ parent = sign, text = "Radio: only traitors hear you", role = "small" })

local function isTraitor(): boolean
    return LocalPlayer.isAlive and LocalPlayer:getValue("traitor:role") == "traitor"
end

local function stop()
    if sign.visible then
        Voice.stopTalking()
        Net.send(Shared.Radio, { on = false })
        sign.visible = false
    end
end

radio.pressed:connect(function()
    if sign.visible then
        stop()
    elseif isTraitor() then
        Net.send(Shared.Radio, { on = true })
        Voice.startTalking()
        words.color = RoleColors.forText("traitor")
        sign.visible = true
    end
end)

radio.released:connect(function()
    if not Accessibility.current().toggleTalk then
        stop()
    end
end)

-- With toggle talk the key may still be "on" when you die; the radio
-- goes quiet then.
Events.LocalPlayerDied:connect(stop)
