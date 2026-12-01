--!strict

local CATEGORY = "Weapons"
local TURN_AROUND = vector.create(0, 180, 0)
local RIFLE = table.freeze({
    viewModel = "rifle_basic",
    hold = "rifle",
    positions = table.freeze({
        holdOffset = table.freeze({ position = vector.create(0, -0.03, 0), rotation = TURN_AROUND }),
        aimPoint = vector.create(0, 0.118, 0.2),
        muzzlePoint = vector.create(0, 0.035, -0.72),
        ejectPoint = vector.create(0.03, 0.04, -0.05),
    }),
    sounds = ({ fire = "rifle_basic_fire", reload = "rifle_basic_reload", draw = "rifle_basic_draw", holster = "rifle_basic_holster" } :: { [string]: string }),
})
local PISTOL = table.freeze({
    viewModel = "pistol_basic",
    hold = "pistol",
    positions = table.freeze({
        holdOffset = table.freeze({ position = vector.create(0, -0.01, 0), rotation = TURN_AROUND }),
        aimPoint = vector.create(0, 0.068, 0.2),
        muzzlePoint = vector.create(0, 0.03, -0.16),
        ejectPoint = vector.create(0.02, 0.04, -0.02),
    }),
    sounds = ({ fire = "pistol_basic_fire", reload = "pistol_basic_reload", draw = "pistol_basic_draw", holster = "pistol_basic_holster" } :: { [string]: string }),
})

local Shotgun = Weapons.define({
    name = "odd_shotgun",
    title = "Shotgun",
    slot = "primary",
    viewModel = RIFLE.viewModel,
    model = "odd_shotgun",
    hold = RIFLE.hold,
    positions = RIFLE.positions,
    sounds = { fire = "shotgun_basic_fire", reload = "shotgun_basic_reload", draw = "shotgun_basic_draw", holster = "shotgun_basic_holster" },
    fireMode = "semi",
    roundsPerMinute = 70,
    magazineSize = 6,
    damage = 12,
    range = 40,
})

local GrenadeLauncher = Weapons.define({
    name = "odd_grenade_launcher",
    title = "Grenade launcher",
    slot = "primary",
    viewModel = RIFLE.viewModel,
    model = "odd_grenade_launcher",
    hold = RIFLE.hold,
    positions = RIFLE.positions,
    sounds = RIFLE.sounds,
    fireMode = "semi",
    roundsPerMinute = 60,
    magazineSize = 4,
    reserveAmmo = 12,
})

local RocketLauncher = Weapons.define({
    name = "odd_rocket_launcher",
    title = "Rocket launcher",
    slot = "primary",
    viewModel = RIFLE.viewModel,
    model = "odd_rocket_launcher",
    hold = RIFLE.hold,
    positions = RIFLE.positions,
    sounds = RIFLE.sounds,
    fireMode = "semi",
    roundsPerMinute = 30,
    magazineSize = 1,
    reserveAmmo = 8,
})

local BombMarker = Weapons.define({
    name = "odd_bomb_marker",
    title = "Bomb marker",
    slot = "secondary",
    viewModel = PISTOL.viewModel,
    model = "odd_bomb_marker",
    hold = PISTOL.hold,
    positions = PISTOL.positions,
    sounds = PISTOL.sounds,
    fireMode = "semi",
    roundsPerMinute = 20,
    magazineSize = 1,
    reserveAmmo = 5,
    range = 400,
})

local GravityGun = Weapons.define({
    name = "odd_gravity_gun",
    title = "Gravity gun",
    slot = "secondary",
    viewModel = PISTOL.viewModel,
    model = "odd_gravity_gun",
    hold = PISTOL.hold,
    positions = PISTOL.positions,
    sounds = PISTOL.sounds,
    fireMode = "semi",
    roundsPerMinute = 240,
    magazineSize = 0,
    reserveAmmo = 0,
    range = 10,
})

local LightningGun = Weapons.define({
    name = "odd_lightning_gun",
    title = "Lightning gun",
    slot = "primary",
    viewModel = RIFLE.viewModel,
    model = "odd_lightning_gun",
    hold = RIFLE.hold,
    positions = RIFLE.positions,
    sounds = { draw = "rifle_basic_draw", holster = "rifle_basic_holster" },
    fireMode = "auto",
    roundsPerMinute = 600,
    magazineSize = 120,
    reserveAmmo = 360,
    damage = 12,
    range = 40,
    spread = 0,
    effects = { impact = "" },
})

local Crossbow = Weapons.define({
    name = "odd_crossbow",
    title = "Crossbow",
    slot = "primary",
    viewModel = RIFLE.viewModel,
    model = "odd_crossbow",
    hold = RIFLE.hold,
    positions = RIFLE.positions,
    sounds = RIFLE.sounds,
    fireMode = "semi",
    roundsPerMinute = 40,
    magazineSize = 1,
    reserveAmmo = 20,
    damage = 80,
})

local Railgun = Weapons.define({
    name = "odd_railgun",
    title = "Railgun",
    slot = "primary",
    viewModel = RIFLE.viewModel,
    model = "odd_railgun",
    hold = RIFLE.hold,
    positions = {
        holdOffset = RIFLE.positions.holdOffset,
        aimPoint = RIFLE.positions.aimPoint,
        muzzlePoint = RIFLE.positions.muzzlePoint,
    },
    sounds = { draw = "rifle_basic_draw", holster = "rifle_basic_holster", reload = "rifle_basic_reload" },
    charge = { seconds = 1.2, minCharge = 0.25 },
    roundsPerMinute = 60,
    magazineSize = 4,
    reserveAmmo = 16,
    damage = 160,
    range = 500,
    spread = 0,
})

-- The Melee Pack (licensed builds) brings a crowbar model, the overhead
-- swing other players see, and a one-handed hold for the KINEMATION arms.
-- Without it, Basic Weapons' plain crowbar is held in Basic Weapons' own
-- one-handed hold, and bodies swing it with the Universal Animation
-- Library's sword attack.
local HAS_MELEE_PACK = Models.get("licensed_melee:crowbar") ~= nil
local CROWBAR_MODEL = if HAS_MELEE_PACK then "licensed_melee:crowbar" else "crowbar_basic"
-- Arms hold it at its grip, turned back over the right shoulder; on its
-- own it sits low on the right of the view.
local CROWBAR_HELD = if HAS_MELEE_PACK
    then { position = vector.zero, rotation = vector.create(60, -25, 0) }
    else { position = vector.zero, rotation = vector.create(60, 0, 0) }

local Crowbar = Weapons.define({
    name = "odd_crowbar",
    title = "Crowbar",
    slot = "melee",
    viewModel = CROWBAR_MODEL,
    model = CROWBAR_MODEL,
    hold = "one_hand_melee", -- the Melee Pack's, or Basic Weapons' own without it
    positions = {
        holdOffset = CROWBAR_HELD,
    },
    fireMode = "auto", -- holding fire keeps swinging
    roundsPerMinute = 60, -- a swing a second: the Melee Pack's 0.82 s swing, then a breath
    magazineSize = 0,
    damage = 35, -- three hits for a full 100 health
    melee = {
        range = 2,
        arc = 60,
        blowSeconds = 0.3, -- the overhead swing's blow lands 0.3 s in
        missSeconds = 1.2, -- a miss swings on through and takes longer to recover
        animation = if HAS_MELEE_PACK then "licensed_melee:overhead_swing" else "ual:Sword_Attack",
    },
    effects = { impact = "melee_impact" },
})

local HandGrenade = Weapons.define({
    name = "odd_hand_grenade",
    title = "Hand grenade",
    slot = "secondary",
    viewModel = "grenade_basic",
    model = "grenade_basic",
    positions = {
        holdOffset = { position = vector.create(0.02, -0.04, 0.2), rotation = vector.create(0, 0, 0) },
    },
    fireMode = "semi",
    roundsPerMinute = 60,
    magazineSize = 1,
    reserveAmmo = 4,
    reloadSeconds = 0.6,
    emptyReloadSeconds = 0.6,
    -- Thrown: Base plays an overhand throw on the body.
    tags = { "thrown" },
})

Spawnlist.add({ id = "odd_shotgun", category = CATEGORY, name = "Shotgun", gives = Shotgun, previewModel = "odd_shotgun_picture" })
Spawnlist.add({ id = "odd_grenade_launcher", category = CATEGORY, name = "Grenade launcher", gives = GrenadeLauncher, previewModel = "odd_grenade_launcher_picture" })
Spawnlist.add({ id = "odd_rocket_launcher", category = CATEGORY, name = "Rocket launcher", gives = RocketLauncher, previewModel = "odd_rocket_launcher_picture" })
Spawnlist.add({ id = "odd_bomb_marker", category = CATEGORY, name = "Bomb marker", gives = BombMarker, previewModel = "odd_bomb_marker_picture" })
Spawnlist.add({ id = "odd_gravity_gun", category = CATEGORY, name = "Gravity gun", gives = GravityGun, previewModel = "odd_gravity_gun_picture" })
Spawnlist.add({ id = "odd_lightning_gun", category = CATEGORY, name = "Lightning gun", gives = LightningGun, previewModel = "odd_lightning_gun_picture" })
Spawnlist.add({ id = "odd_crossbow", category = CATEGORY, name = "Crossbow", gives = Crossbow, previewModel = "odd_crossbow_picture" })
Spawnlist.add({ id = "odd_railgun", category = CATEGORY, name = "Railgun", gives = Railgun, previewModel = "odd_railgun_picture" })
Spawnlist.add({ id = "odd_crowbar", category = CATEGORY, name = "Crowbar", gives = Crowbar, previewModel = if HAS_MELEE_PACK then nil else "odd_crowbar_picture" })
Spawnlist.add({ id = "odd_hand_grenade", category = CATEGORY, name = "Hand grenade", gives = HandGrenade, previewModel = "odd_hand_grenade_picture" })

return table.freeze({
    Shotgun = Shotgun,
    GrenadeLauncher = GrenadeLauncher,
    RocketLauncher = RocketLauncher,
    BombMarker = BombMarker,
    GravityGun = GravityGun,
    LightningGun = LightningGun,
    Crossbow = Crossbow,
    Railgun = Railgun,
    Crowbar = Crowbar,
    HandGrenade = HandGrenade,
})
