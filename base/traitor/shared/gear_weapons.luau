--!strict

-- ============================================================
-- Traitor: gear you carry
-- ============================================================
-- Everything in the gear shop is something you carry with your
-- weapons. Buying puts it there without taking it out, so nobody
-- sees you buy. You take it out yourself when you want to use it,
-- and from then on anyone looking can see it in your hands.
--
-- The quiet pistol is a gun like any other. The tracker dart is a
-- gun too, with two darts. The wall charge, the decoy, and the med
-- kit are tools (`kind = "tool"`): they never shoot, and left click
-- puts them down (server/gear_tools.luau). Defined in shared/ so
-- both sides know them.
-- ============================================================

local Placing = require("./gear_placing")

-- Everything but the quiet pistol goes in the utility slot (5 at
-- first), apart from the guns lying around the map.
local GEAR_SLOT = "utility"
local TURN_AROUND = vector.create(0, 180, 0)
local PISTOL_POSITIONS = table.freeze({
    holdOffset = table.freeze({ position = vector.create(0, -0.01, 0), rotation = TURN_AROUND }),
    aimPoint = vector.create(0, 0.068, 0.2),
    muzzlePoint = vector.create(0, 0.03, -0.16),
    ejectPoint = vector.create(0.02, 0.04, -0.02),
})
local NO_EFFECTS = table.freeze({ muzzle = "", casing = "", impact = "" })

-- ============================================================
-- 1. The quiet pistol
-- ============================================================
-- The base pistol, firing muffled shots (assets/sounds) that carry
-- only a few meters. It needs the basic_weapons mod for its model.

local QuietPistol: WeaponDescriptor? = nil
if Weapons.get("pistol_basic") then
    QuietPistol = Weapons.define({
        name = "quiet_pistol",
        title = "Quiet pistol",
        slot = "secondary",
        model = "pistol_basic",
        viewModel = "pistol_basic",
        hold = "pistol",
        positions = PISTOL_POSITIONS,
        sounds = { fire = "quiet_pistol_fire" },
        magazineSize = 10,
        reserveAmmo = 20,
        fireMode = "semi",
        roundsPerMinute = 300,
        damage = 28,
        range = 80,
        spread = 0.5,
        reloadSeconds = 1.8,
        emptyReloadSeconds = 2.2,
        drawSeconds = 0.35,
        holsterSeconds = 0.3,
        quickSwitchSeconds = 0.2,
        recoil = { kick = 1.2, sideways = 0.3, recovery = 8 },
    })
end

-- ============================================================
-- 2. The tools
-- ============================================================
-- No `hold`, so each is the plain model in your hand, moved by
-- `holdOffset`. They never need ammo, and right click doesn't zoom.

local function tool(name: string, title: string, holdOffset: vector): WeaponDescriptor
    local model = Placing.PLACED[name].model
    return Weapons.define({
        name = name,
        title = title,
        slot = GEAR_SLOT,
        kind = "tool",
        model = model,
        viewModel = model,
        positions = { holdOffset = { position = holdOffset, rotation = vector.zero } },
        magazineSize = 0,
        aimZoom = 1,
        drawSeconds = 0.3,
        holsterSeconds = 0.25,
        effects = NO_EFFECTS,
    })
end

local WallCharge = tool("wall_charge", "Wall charge", vector.create(0, -0.02, -0.05))
local Decoy = tool("decoy", "Decoy", vector.create(0.18, -0.24, -0.3))
local MedKit = tool("med_kit", "Med Kit", vector.create(0.2, -0.28, -0.35))

-- ============================================================
-- 3. The tracker dart
-- ============================================================
-- The base pistol shape, firing a quiet dart that does no harm. Two
-- darts, so one miss doesn't waste the mark; it's gone once both are
-- used.

local TrackerDart = Weapons.define({
    name = "tracker_dart",
    title = "Tracker dart",
    slot = GEAR_SLOT,
    model = "basic_weapons:pistol_basic",
    viewModel = "basic_weapons:pistol_basic",
    hold = "pistol",
    positions = PISTOL_POSITIONS,
    sounds = { fire = "quiet_pistol_fire" },
    effects = NO_EFFECTS,
    magazineSize = 2,
    reserveAmmo = 0,
    fireMode = "semi",
    roundsPerMinute = 60,
    damage = 0,
    range = 40,
    spread = 0,
    drawSeconds = 0.35,
    holsterSeconds = 0.3,
    recoil = { kick = 0.6, sideways = 0.1, recovery = 8 },
})

return table.freeze({
    QuietPistol = QuietPistol,
    WallCharge = WallCharge,
    Decoy = Decoy,
    MedKit = MedKit,
    TrackerDart = TrackerDart,
})
