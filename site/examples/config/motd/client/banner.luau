--!strict

-- The message as a banner at the top of the screen, for ten seconds.
local Shared = require("../shared/motd")

Net.listen(Shared.Motd, function(message)
    local banner = UI.panel({ anchor = "top_center", offset = { x = 0, y = 24 }, box = "window", gap = 4 })
    UI.label({ parent = banner, text = message.title, role = "heading" })
    UI.label({ parent = banner, text = message.text })
    Timers.after(10, function()
        banner:destroy()
    end)
end)
