--!strict

local card = UI.panel({
    anchor = "top_left",
    offset = { x = 32, y = 32 },
    box = "card",
})

UI.label({
    parent = card,
    text = "Hello from My Mod!",
})

Messages.post("base:hud", { health = false })
