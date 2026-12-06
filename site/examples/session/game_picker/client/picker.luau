--!strict

-- A window with every installed game mode, and a button for each map
-- that mode fits. Pressing one starts that game: Session.start leaves
-- this one and loads the new one, the way a main menu does.
local sizes = UI.getTheme().sizes
local window = UI.window({ title = "Pick a game", anchor = "center" })
local list = UI.panel({ parent = window, gap = sizes.gapLarge })

for _, gameMode in Session.gameModes() do
    local section = UI.panel({ parent = list, gap = sizes.gapSmall })
    UI.label({ parent = section, text = gameMode.name, role = "heading" })
    local maps = UI.panel({ parent = section, layout = "row", gap = sizes.gapSmall })
    for _, map in Session.maps(gameMode.id) do
        local button = UI.button({ parent = maps, text = map.name })
        button.pressed:connect(function()
            Session.start({ gameMode = gameMode.id, map = map.id })
        end)
    end
end
