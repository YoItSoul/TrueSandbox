--!strict

-- A button for each map, with its votes so far. A press sends your
-- vote; the counts change only when the server's totals arrive.
local Shared = require("../shared/vote")

local window = UI.window({ title = "Vote for the next map", anchor = "center" })
local buttons: { UIButton } = {}

for index, name in Shared.CHOICES do
    local button = UI.button({ parent = window, text = name, width = 260 })
    button.pressed:connect(function()
        Net.send(Shared.Vote, { choice = index })
    end)
    buttons[index] = button
end

Net.listen(Shared.Totals, function(data)
    for index, name in Shared.CHOICES do
        local count = data.counts[index] or 0
        buttons[index].text = `{name}   {count} {if count == 1 then "vote" else "votes"}`
    end
end)

-- For the picture: this player votes for Foundry.
Net.send(Shared.Vote, { choice = 2 })
