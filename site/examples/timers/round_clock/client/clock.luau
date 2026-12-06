--!strict

-- A clock at the top of the screen, counting down to the time the
-- server sent. Timers.now() is the server's clock here too, so the
-- seconds left are worked out each frame from it.
local Round = require("../shared/round")

local sizes = UI.getTheme().sizes
local endsAt = 0
local shownSeconds = -1
local card = UI.panel({ anchor = "top_center", offset = { x = 0, y = 24 }, layout = "row", gap = sizes.gapSmall, box = "window", visible = false })
UI.label({ parent = card, text = "Round ends in", verticalAlign = "center" })
local timeLeft = UI.label({ parent = card, text = "", role = "heading" })

Net.listen(Round.RoundEnds, function(data)
    endsAt = data.at
    card.visible = true
end)
Net.send(Round.AskRound, {})

Events.Update:connect(function()
    local secondsLeft = math.max(0, math.ceil(endsAt - Timers.now()))
    if secondsLeft ~= shownSeconds then
        shownSeconds = secondsLeft
        timeLeft.text = string.format("%d:%02d", secondsLeft // 60, secondsLeft % 60)
    end
end)
