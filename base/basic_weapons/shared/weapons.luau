--!strict

local TURN_AROUND = vector.create(0, 180, 0)
local PISTOL_HOLD = table.freeze({ position = vector.create(0, -0.01, 0), rotation = TURN_AROUND })
local RIFLE_HOLD = table.freeze({ position = vector.create(0, -0.03, 0), rotation = TURN_AROUND })

-- Our own holds, seen with Base's mannequin arms (source/make_arms.gd
-- makes them and their clips). A mod that defines a hold by the same
-- name after this one replaces it.
local function animationsFor(hold: string): { [string]: string }
    return {
        idle = `{hold}_idle`,
        fire = `{hold}_fire`,
        draw = `{hold}_draw`,
        holster = `{hold}_holster`,
        reload = `{hold}_reload`,
        reloadEmpty = `{hold}_reload`,
    }
end

-- When the left hand has the magazine out in our reloads: it takes it
-- 0.45 s into the 2.1 s clip and puts it back 1.6 s in
-- (source/make_arms.gd), as shares of the clip.
local MAGAZINE_OUT = table.freeze({ reload = { 0.45 / 2.1, 1.6 / 2.1 }, reloadEmpty = { 0.45 / 2.1, 1.6 / 2.1 } })

-- The licensed packs' holds win while they're installed, whichever mod
-- loads first.
if Models.get("kinemation_weapons:operator_arms") == nil then
    Weapons.defineHold({ name = "rifle", arms = "arms", animations = animationsFor("rifle"), magazineInHand = MAGAZINE_OUT })
    Weapons.defineHold({ name = "pistol", arms = "arms", animations = animationsFor("pistol"), magazineInHand = MAGAZINE_OUT })
    Weapons.defineHold({ name = "handgun", arms = "arms", animations = animationsFor("pistol"), magazineInHand = MAGAZINE_OUT })
    Weapons.defineHold({ name = "hand", arms = "arms", animations = { idle = "pistol_idle" } })
end
-- The licensed packs have no grenade hold, so this one is always ours.
Weapons.defineHold({ name = "grenade", arms = "arms", animations = animationsFor("grenade") })
if Models.get("licensed_melee:crowbar") == nil then
    Weapons.defineHold({
        name = "one_hand_melee",
        arms = "arms",
        feel = "basic_melee",
        animations = { idle = "melee_idle", draw = "melee_draw", holster = "melee_holster" },
    })
end

local Pistol = Weapons.define({
    name = "pistol_basic",
    title = "Basic pistol",
    slot = "secondary",
    model = "pistol_basic",
    viewModel = "pistol_basic",
    hold = "pistol",
    -- The reload carries this in the left hand (source/split_magazines.py).
    magazineNode = "magazine",
    positions = {
        holdOffset = PISTOL_HOLD,
        aimPoint = vector.create(0, 0.068, 0.2),
        muzzlePoint = vector.create(0, 0.03, -0.16),
        ejectPoint = vector.create(0.02, 0.04, -0.02),
    },
    sounds = { fire = "pistol_basic_fire", reload = "pistol_basic_reload", draw = "pistol_basic_draw", holster = "pistol_basic_holster" },
    magazineSize = 15,
    reserveAmmo = 45,
    fireMode = "semi",
    roundsPerMinute = 400,
    damage = 22,
    range = 120,
    spread = 0.6,
    reloadSeconds = 1.6,
    emptyReloadSeconds = 2.0,
    drawSeconds = 0.35,
    holsterSeconds = 0.3,
    quickSwitchSeconds = 0.2,
    recoil = { kick = 1.6, sideways = 0.4, recovery = 8 },
    gunRecoil = { pitch = 5, roll = 1.5, kickback = 0.025 },
})

local Rifle = Weapons.define({
    name = "rifle_basic",
    title = "Basic rifle",
    slot = "primary",
    model = "rifle_basic",
    viewModel = "rifle_basic",
    hold = "rifle",
    -- The reload carries this in the left hand (source/split_magazines.py).
    magazineNode = "magazine",
    positions = {
        holdOffset = RIFLE_HOLD,
        aimPoint = vector.create(0, 0.118, 0.2),
        muzzlePoint = vector.create(0, 0.035, -0.72),
        ejectPoint = vector.create(0.03, 0.04, -0.05),
    },
    sounds = { fire = "rifle_basic_fire", reload = "rifle_basic_reload", draw = "rifle_basic_draw", holster = "rifle_basic_holster" },
    magazineSize = 30,
    reserveAmmo = 90,
    fireMode = "auto",
    roundsPerMinute = 650,
    damage = 30,
    range = 300,
    spread = 0.35,
    reloadSeconds = 2.2,
    emptyReloadSeconds = 2.7,
    drawSeconds = 0.55,
    holsterSeconds = 0.45,
    recoil = { kick = 0.9, sideways = 0.35, recovery = 6 },
    gunRecoil = { pitch = 1.5, roll = 1, kickback = 0.02 },
    attachmentSlots = { "optic", "muzzle", "grip" },
})

local RedDot = Weapons.defineAttachment({
    name = "red_dot_basic",
    slot = "optic",
    aimZoom = 1.6,
    spreadMultiplier = 0.85,
})

Spawnlist.add({ id = "pistol_basic", category = "Weapons", name = "Basic pistol", gives = Pistol, previewModel = "pistol_basic_picture" })
Spawnlist.add({ id = "rifle_basic", category = "Weapons", name = "Basic rifle", gives = Rifle, previewModel = "rifle_basic_picture" })

return table.freeze({ Pistol = Pistol, Rifle = Rifle, RedDot = RedDot })
