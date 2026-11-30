--!strict

-- ============================================================
-- The beanbag shotgun
-- ============================================================
-- It borrows the basic rifle's model and the basic shotgun's
-- sounds. It sits in the utility slot, next to the stun grenade.

local TURN_AROUND = vector.create(0, 180, 0)

local Beanbag = Weapons.define({
    name = "beanbag_shotgun",
    title = "Beanbag shotgun",
    slot = "utility",
    -- Other mods can look for the "less_lethal" tag to tell less-lethal
    -- force apart, so a copy of this mod should keep it.
    tags = { "less_lethal" },
    viewModel = "basic_weapons:rifle_basic",
    model = "basic_weapons:rifle_basic",
    hold = "rifle",
    positions = {
        holdOffset = { position = vector.create(0, -0.03, 0), rotation = TURN_AROUND },
        aimPoint = vector.create(0, 0.118, 0.2),
        muzzlePoint = vector.create(0, 0.035, -0.72),
        ejectPoint = vector.create(0.03, 0.04, -0.05),
    },
    sounds = {
        fire = "basic_weapons:shotgun_basic_fire",
        reload = "basic_weapons:shotgun_basic_reload",
        draw = "basic_weapons:shotgun_basic_draw",
        holster = "basic_weapons:shotgun_basic_holster",
    },
    fireMode = "semi",
    roundsPerMinute = 50,
    magazineSize = 4,
    reserveAmmo = 12,
    damage = 6,
    range = 25,
})

Spawnlist.add({ id = "beanbag_shotgun", category = "Equipment", name = "Beanbag shotgun", gives = Beanbag, previewModel = "beanbag_shotgun_picture" })

return table.freeze({ Beanbag = Beanbag })
