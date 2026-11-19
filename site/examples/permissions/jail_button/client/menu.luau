--!strict

-- A small menu whose Jail button only shows for players who may jail people. The server still
-- checks every request: this only decides what to show.
local menu = UI.panel({ anchor = "center_right", offset = { x = -32, y = 0 }, box = "card", gap = 12 })
UI.label({ parent = menu, text = "Players", role = "heading" })
UI.button({ parent = menu, text = "Report" })
local jailButton = UI.button({ text = "Jail", parent = menu })

local function showWhatICanDo()
    jailButton.visible = Permissions.has(LocalPlayer, "jail")
end

Events.PermissionsChanged:connect(showWhatICanDo)
showWhatICanDo()
