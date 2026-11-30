--!strict

local board = UI.screen({
    position = vector.create(4, 1.6, -9.85),
    rotation = vector.create(0, 180, 0),
    size = { x = 1.6, y = 0.6 },
    interactive = true,
    gap = 16,
})
UI.label({ parent = board, text = "Crates", role = "title" })
UI.label({ parent = board, text = "Look at the button and press use.", role = "small" })
local buy = UI.button({ parent = board, text = "Buy one", style = "primary" })
buy.pressed:connect(function()
    Log.info("Bought a crate")
end)
