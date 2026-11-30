--!strict

UI.setTheme({ style = "light", accent = Color.fromHex("#2f7de1") })
local menu = UI.panel({ anchor = "center", gap = 10, width = 420 })
UI.label({ parent = menu, text = "Workshop", role = "title" })
UI.button({ parent = menu, text = "Save build", style = "primary", align = "center" })
UI.checkbox({ parent = menu, text = "Share with friends", checked = true })
