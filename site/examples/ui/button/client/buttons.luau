--!strict

local menu = UI.panel({ anchor = "center", gap = 10, width = 360 })
local play = UI.button({ parent = menu, text = "Play", style = "primary", align = "center" })
UI.button({ parent = menu, text = "Settings", align = "center" })
UI.button({ parent = menu, text = "Props", style = "quiet", selected = true })
UI.button({ parent = menu, text = "Weapons", style = "quiet" })
UI.button({ parent = menu, text = "Join a server", enabled = false, align = "center" })
play.pressed:connect(function()
    Log.info("Play pressed")
end)
