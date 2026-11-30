--!strict

local window = UI.panel({ anchor = "center", layout = "row", gap = 32 })
local side = UI.panel({ parent = window, box = "side", gap = 12 })
UI.label({ parent = side, text = "Settings", role = "title" })
UI.button({ parent = side, text = "Graphics", style = "quiet", selected = true })
UI.button({ parent = side, text = "Sound", style = "quiet" })

local page = UI.panel({ parent = window, gap = 16 })
UI.label({ parent = page, text = "Graphics", role = "heading" })
local group = UI.panel({ parent = page, box = "card", gap = 12 })
UI.label({ parent = group, text = "Quality", role = "caption" })
UI.checkbox({ parent = group, text = "Live lighting", checked = true })
UI.label({ parent = group, text = "Light bounces around rooms.", role = "small" })
UI.button({ parent = page, text = "Close", style = "primary" })
