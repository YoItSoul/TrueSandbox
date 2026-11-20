--!strict

local column = UI.panel({ anchor = "center", box = "card", gap = 8 })
UI.label({ parent = column, text = "Health", role = "caption" })
UI.bar({ parent = column, value = LocalPlayer.bind.health, max = LocalPlayer.bind.maxHealth, width = 320 })
UI.label({ parent = column, text = "Stamina", role = "caption" })
local stamina = UI.bar({ parent = column, value = 70, max = 100, width = 320, height = 10, color = Color.fromHex("#4fa3ff") })
stamina.value = 64
