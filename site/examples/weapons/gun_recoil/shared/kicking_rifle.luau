--!strict

-- Basic Weapons' rifle, made to kick hard in your hands: each shot
-- tips it up about 6 degrees, rolls it a little, and pushes it 4 cm
-- back at you, half as much while aiming. Where the shots go isn't
-- changed: that's `recoil`, the aim kick, left as it is.
local KickingRifle = Weapons.define({
    name = "kicking_rifle",
    slot = "primary",
    model = "basic_weapons:rifle_basic",
    fireMode = "auto",
    roundsPerMinute = 600,
    magazineSize = 100,
    gunRecoil = { pitch = 6, roll = 2, kickback = 0.04, whileAiming = 0.5 },
})

return KickingRifle
