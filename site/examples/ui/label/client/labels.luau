--!strict

local card = UI.panel({ anchor = "center", gap = 6, width = 520 })
UI.label({ parent = card, text = "Workshop", role = "title" })
UI.label({ parent = card, text = "Saved builds", role = "heading" })
UI.label({ parent = card, text = "Pick a build to spawn it where you look." })
UI.label({ parent = card, text = "Builds you made on this server.", role = "small" })
UI.label({ parent = card, text = "QUALITY", role = "caption" })
UI.label({ parent = card, text = "3 builds won't fit here", color = Color.fromHex("#ff8a65") })
