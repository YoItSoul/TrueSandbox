--!strict

-- ============================================================
-- The Skate Park
-- ============================================================
-- A map made in Blender (tools/blender/make_skate_park.py) instead
-- of out of building blocks. The whole park is one model with
-- exact collision (see assets/models.toml), placed once, frozen,
-- and tagged "map" so tools leave it alone.
--
-- Then a few loose things to throw around.
-- ============================================================

Entities.spawn("skate_park", vector.create(0, 0, 0), { frozen = true, tags = { "map" } })

local LOOSE = {
    { model = "crate_small", at = vector.create(-12, 0.5, -2) },
    { model = "crate_small", at = vector.create(-11, 0.5, -2) },
    { model = "true:oil_drum", at = vector.create(8, 0.5, 4) },
    { model = "true:old_tyre", at = vector.create(4, 0.3, -4) },
    { model = "crate_large", at = vector.create(-4, 1, 6) },
}

-- The loose things come from other mods; a game mode that doesn't
-- load them just gets an emptier park.
for _, thing in LOOSE do
    pcall(function()
        Entities.spawn(thing.model, thing.at)
    end)
end
