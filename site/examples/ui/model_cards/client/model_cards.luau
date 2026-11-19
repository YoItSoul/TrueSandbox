--!strict

-- The first six props on the spawn list, each on a card with the model's picture and its
-- name. Pressing a card asks the server to spawn it.
local grid = UI.panel({ anchor = "center", layout = "grid", columns = 3, gap = 8 })
local shown = 0

for _, item in Spawnlist.all() do
    local model = item.spawns
    if model and item.category == "Props" and shown < 6 then
        shown += 1
        local tile = UI.card({ parent = grid, gap = 4 })
        UI.image({ parent = tile, model = model, width = 128, height = 128 })
        UI.label({ parent = tile, text = item.name, align = "center", textSize = 18 })
        tile.pressed:connect(function()
            Spawnlist.request(item)
        end)
        tile.hoverChanged:connect(function(isHovered)
            Log.info(if isHovered then `pointing at {item.name}` else "moved off")
        end)
    end
end
