--!strict

-- A board standing in front of spawn, drawn into the world. Look at its button and press use (E)
-- to take a crate: the press is only this player's, so the button asks the server, which decides.

local Board = require("../shared/board")

local board = UI.screen({
    position = Board.POSITION,
    rotation = vector.create(0, 180, 0),
    size = { x = 1.6, y = 0.9 },
    interactive = true,
    reach = Board.REACH,
    gap = 16,
})
UI.label({ parent = board, text = "Crates", role = "title" })
UI.label({ parent = board, text = "Free today, one every two seconds.", role = "small" })
local take = UI.button({ parent = board, text = "Take a crate", style = "primary" })

take.pressed:connect(function()
    Net.send(Board.TakeCrate, {})
end)
