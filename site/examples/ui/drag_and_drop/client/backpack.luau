--!strict

local SLOT = 96
local pictures = { "assets/coin.png", "assets/gem.png", "", "assets/coin.png", "", "assets/gem.png", "", "" }

local backpack = UI.window({ title = "Backpack", layout = "grid", columns = 4, gap = 8, resizable = false })
local slots: { UICard } = {}

local function show(slot: number)
    local card, picture = slots[slot], pictures[slot]
    card:destroyChildren()
    card.dragKind = if picture ~= "" then "item" else nil
    if picture ~= "" then
        UI.image({ parent = card, file = picture, width = SLOT - 24, height = SLOT - 24 })
    end
end

for slot = 1, #pictures do
    slots[slot] = UI.card({ parent = backpack, width = SLOT, height = SLOT, dropKinds = { "item" } })
    show(slot)
end

for target, card in slots do
    card.dropped:connect(function(drop)
        local from = table.find(slots, drop.source :: UICard)
        if from then
            pictures[from], pictures[target] = pictures[target], pictures[from]
            show(from)
            show(target)
        end
    end)
end
