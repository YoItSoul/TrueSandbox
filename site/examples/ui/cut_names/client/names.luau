--!strict

local WIDTH = 260
local NAMES = { "Sam", "Alexandria the Unstoppable", "Bea from the night shift" }
local ABOUT = "A server for building big things together, with weekly contests and a friendly crowd."

local card = UI.panel({ anchor = "center", box = "card", gap = 8, width = WIDTH + 40 })
for _, name in NAMES do
    UI.label({ parent = card, text = UI.fit(name, WIDTH, { textSize = 22 }), textSize = 22 })
end
UI.label({
    parent = card,
    text = UI.fit(ABOUT, WIDTH, { textSize = 18, lines = 2 }),
    textSize = 18,
    width = WIDTH,
})
