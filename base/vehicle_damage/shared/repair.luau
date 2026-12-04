--!strict

-- ============================================================
-- The Repair tool
-- ============================================================
-- A tool for Base's tool gun. Click where a missing part goes, or on
-- a flat wheel, and it's back. Right click fixes the whole vehicle,
-- a wreck too. The server does the fixing (server/vehicle_damage.luau).

local NAME = Tools.define("repair", {
    title = "Repair",
    category = "Building",
    hint = "Click where a vehicle's missing part goes, or a flat wheel, to fix it. {aim} fixes the whole vehicle",
    catches = 1,
    aims = "entities",
    rightClick = true,
})

return table.freeze({ NAME = NAME })
