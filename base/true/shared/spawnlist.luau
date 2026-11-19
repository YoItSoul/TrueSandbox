--!strict

-- Every shared prop in the spawn menu, under Props.
local CATEGORY = "Props"

local ITEMS = {
    { name = "Oil drum", model = "oil_drum" },
    { name = "Plastic chair", model = "plastic_chair" },
    { name = "Round table", model = "round_table" },
    { name = "Cardboard box", model = "cardboard_box" },
    { name = "Wooden bucket", model = "wooden_bucket" },
    { name = "Plastic crate", model = "plastic_crate" },
    { name = "Pipe lamp", model = "pipe_lamp" },
    { name = "Potted plant", model = "potted_plant" },
    { name = "Old tyre", model = "old_tyre" },
    { name = "Road barrier", model = "road_barrier" },
    { name = "Classic armchair", model = "armchair_classic" },
    { name = "Red barrel", model = "barrel_red" },
    { name = "Tall shelf", model = "shelf_tall" },
    { name = "Bar stool", model = "bar_stool" },
    { name = "Barrel stove", model = "barrel_stove" },
    { name = "Worn road barrier", model = "road_barrier_worn" },
    { name = "Covered car", model = "covered_car" },
    { name = "Desk lamp", model = "desk_lamp" },
    { name = "Drawer cabinet", model = "drawer_cabinet" },
    { name = "Air conditioner units", model = "aircon_units" },
    { name = "Hand truck", model = "hand_truck" },
    { name = "Hanging lamp", model = "hanging_lamp" },
    { name = "Storage cart", model = "storage_cart" },
    { name = "Ladder", model = "ladder" },
    { name = "Jerrycan", model = "jerrycan" },
    { name = "Office desk", model = "office_desk" },
    { name = "Trash cans", model = "trash_cans" },
    { name = "Modern armchair", model = "armchair_modern" },
    { name = "Ceiling lamp", model = "ceiling_lamp" },
    { name = "Nightstand", model = "nightstand" },
    { name = "Milk crate", model = "milk_crate" },
    { name = "Welding cart", model = "welding_cart" },
    { name = "Tall potted plant", model = "potted_plant_tall" },
    { name = "Leafy potted plant", model = "potted_plant_leafy" },
    { name = "Security light", model = "security_light" },
    { name = "Wooden chest", model = "wooden_chest" },
    { name = "Green wine bottle", model = "wine_bottle_green" },
    { name = "Clear wine bottle", model = "wine_bottle_clear" },
    { name = "Amber wine bottle", model = "wine_bottle_orange" },
    { name = "Sparkling wine bottle", model = "wine_bottle_yellow" },
    { name = "Blue vase", model = "blue_vase" },
    { name = "White vase", model = "white_vase" },
    { name = "Round vase", model = "round_vase" },
    { name = "Flower jug", model = "flower_jug" },
    { name = "Clay pot", model = "clay_pot" },
    { name = "Wooden stool", model = "wooden_stool" },
    { name = "Wooden box", model = "wooden_box" },
    { name = "Monkey head", model = "monkey_head" },
}

for _, item in ITEMS do
    Spawnlist.add({ id = item.model, category = CATEGORY, name = item.name, spawns = item.model })
end

return table.freeze(ITEMS)
