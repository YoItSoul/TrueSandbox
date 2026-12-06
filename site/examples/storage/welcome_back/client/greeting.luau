--!strict

-- Counts your games with this mod, and remembers when the last one
-- was, in Storage: this mod's own saves on your computer, still there
-- next time. The greeting says so for a few seconds as you start.
local visits = Storage.get("visits", 0) :: number
local lastTime = Storage.get("last_time") :: number?
Storage.set("visits", visits + 1)
Storage.set("last_time", os.time())

local text = if visits == 0
    then "Welcome! This is your first game with this mod."
    else `Welcome back! Game {visits + 1}, last played {os.date("%B %d", lastTime or os.time())}.`

local card = UI.panel({ anchor = "top_center", offset = { x = 0, y = 24 }, box = "window" })
UI.label({ parent = card, text = text })
Timers.after(8, function()
    card:destroy()
end)
