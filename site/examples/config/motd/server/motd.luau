--!strict

-- The host writes the message in motd.toml, in the server folder. The
-- first time, the game makes the file from this template, and never
-- writes it again, so the host's edits stay. It's read again for each
-- player who joins, so a change shows without a restart.
local Shared = require("../shared/motd")

local TEMPLATE = [[
# Shown to everyone who joins.
title = "Welcome to the server"
text = "Be kind, build big, and ask an admin if you need a hand."
]]

local function current(): (string, string)
    local loaded = Config.load(TEMPLATE)
    if loaded.problem then
        Log.warn(loaded.problem)
    end
    local values: { [string]: JsonValue } = loaded.values or {}
    local title = if type(values.title) == "string" then values.title else "Welcome"
    local text = if type(values.text) == "string" then values.text else ""
    return title, text
end

Players.each(function(player)
    local title, text = current()
    Net.sendTo(Shared.Motd, player, { title = title, text = text })
end)
