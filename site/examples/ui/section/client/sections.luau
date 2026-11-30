--!strict

local side = UI.panel({ anchor = "center", gap = 8, width = 360 })
local building = UI.section({ parent = side, title = "Building" })
UI.button({ parent = building, text = "Walls", style = "quiet" })
UI.button({ parent = building, text = "Floors", style = "quiet" })
local lights = UI.section({ parent = side, title = "Lights", expanded = false })
UI.button({ parent = lights, text = "Lamps", style = "quiet" })
