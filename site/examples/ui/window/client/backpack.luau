--!strict

local backpack = UI.window({
    title = "Backpack",
    remember = "backpack",
    width = 520,
    height = 560,
    minWidth = 360,
    minHeight = 320,
    gap = 12,
})
UI.label({ parent = backpack, text = "5 of 20 slots used", role = "small" })
local items = UI.scroll({ parent = backpack, height = 120, gap = 4, grow = true })
for _, name in { "Rope", "Lantern", "Crowbar", "Duct tape", "Flare gun" } do
    UI.button({ parent = items, text = name, style = "quiet" })
end
UI.button({ parent = backpack, text = "Drop all", style = "primary", align = "center" })

backpack.closed:connect(function()
    Log.info("Closed the backpack. It opens where it was left next time.")
end)
