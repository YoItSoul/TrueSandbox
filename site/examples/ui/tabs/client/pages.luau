--!strict

local window = UI.panel({ anchor = "center", gap = 12, width = 560 })
local tabs = UI.tabs({ parent = window, tabs = { "Props", "Weapons", "Vehicles" } })
local pages = {
    UI.label({ parent = window, text = "Crates, barrels, and chairs." }),
    UI.label({ parent = window, text = "Pistols and rifles.", visible = false }),
    UI.label({ parent = window, text = "Carts and buggies.", visible = false }),
}
tabs.changed:connect(function(picked)
    for index, page in pages do
        page.visible = index == picked
    end
end)
