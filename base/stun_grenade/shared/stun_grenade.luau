--!strict

-- ============================================================
-- The grenade and its one message
-- ============================================================

local StunGrenade = Weapons.define({
    name = "stun_grenade",
    title = "Stun grenade",
    slot = "utility",
    viewModel = "basic_weapons:grenade_basic",
    model = "basic_weapons:grenade_basic",
    positions = {
        holdOffset = { position = vector.create(0.02, -0.04, 0.2), rotation = vector.create(0, 0, 0) },
    },
    fireMode = "semi",
    roundsPerMinute = 60,
    magazineSize = 1,
    reserveAmmo = 2,
    reloadSeconds = 0.6,
    emptyReloadSeconds = 0.6,
    damage = 0,
    -- Thrown: Base plays an overhand throw on the body.
    tags = { "thrown" },
})

-- How hard the flash hit you, from 0 to 1, and how many seconds the
-- white-out takes to fade. The server works both out from how far
-- you were, whether a wall was in the way, and whether you were
-- looking at it.
local Blinded: NetDescriptor<{ strength: number, seconds: number }> =
    Net.define("stun_grenade_blinded", { strength = "number", seconds = "number" })

Spawnlist.add({ id = "stun_grenade", category = "Equipment", name = "Stun grenade", gives = StunGrenade, previewModel = "stun_grenade_picture" })

return table.freeze({ StunGrenade = StunGrenade, Blinded = Blinded })
