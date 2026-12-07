--!strict

-- ============================================================
-- Toast: the host's look
-- ============================================================
-- Toasts themselves come from the engine: any server mod shows one
-- with Toasts.show(text, { to = player }), or to everyone without
-- `to`. This side only sends the host's look.
--
-- A server's host changes how toasts look for everyone in toast.toml,
-- in the server folder: each player's game gets the host's settings
-- as it joins, and again when the host types toast_reload.
-- ============================================================

local Shared = require("../shared/toast")

local TEMPLATE = [[
# How toasts look on this server. Take the # off a line to use it;
# anything left out stays as the game has it. A player's own mods can
# still change their look on their own game.

# Where they sit: bottom_right, bottom_left, top_right, top_left,
# bottom_center, or top_center, and how far in from there, in pixels
# (y = -1 is just above the ammo card, which grows with the screen).
# corner = "bottom_right"
# x = 32
# y = -1

# How many show at once, and the widest one gets, in pixels (0 is 30
# times the text size).
# mostShown = 3
# width = 0

# Text size in pixels (0 is the game's HUD text, which follows the
# screen's height), and bold.
# textSize = 0
# bold = false

# Colors as "#rrggbb" or "#rrggbbaa"; "" is the theme's.
# textColor = ""
# boxColor = ""

# The box: its corner radius (-1 is the theme's), the room round the
# words (-1 goes with the text size), and the room between toasts, in
# pixels.
# corners = -1
# padX = -1
# padY = -1
# gap = 6

# How long one stays, and how long it fades in and out, in seconds.
# seconds = 4
# fadeSeconds = 0.3
]]

local hostsLook = ""

local function readLook()
    local loaded = Config.load(TEMPLATE)
    if loaded.problem then
        Log.warn(`toast.toml: {loaded.problem}`)
        return
    end
    local values: { [string]: JsonValue } = loaded.values or {}
    hostsLook = if next(values) then Json.encode(values) else ""
end

local function sendLook(player: ServerPlayer?)
    if hostsLook == "" then
        return
    elseif player then
        Net.sendTo(Shared.LookSent, player, { look = hostsLook })
    else
        Net.broadcast(Shared.LookSent, { look = hostsLook })
    end
end

readLook()
Events.PlayerJoined:connect(function(player)
    sendLook(player)
end)

Console.command("toast_reload", { help = "toast_reload: reads toast.toml again and sends its look to everyone" }, function()
    readLook()
    sendLook(nil)
end)
