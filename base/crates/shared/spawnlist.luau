--!strict

local CATEGORY = "Props"

local ITEMS = {
    { name = "Small crate", model = "crate_small" },
    { name = "Large crate", model = "crate_large" },
}

for _, item in ITEMS do
    Spawnlist.add({ id = item.model, category = CATEGORY, name = item.name, spawns = item.model })
end

return table.freeze(ITEMS)
