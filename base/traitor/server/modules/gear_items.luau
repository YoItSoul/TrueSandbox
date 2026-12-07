--!strict

-- ============================================================
-- Traitor: what each piece of gear does once it's used
-- ============================================================
-- server/gear_tools.luau decides when gear is used and where it
-- goes. This file is what happens next: the charge beeps and goes
-- off, the decoy fires make-believe shots, the med kit heals, and
-- the tracker dart tells the shooter where their mark is.
--
-- Everything counts time with Timers, the server's clock, so the
-- frame rate never makes a charge go off sooner or a mark last
-- longer. Placed gear carries a tag (traitor_wall_charge,
-- traitor_decoy, traitor_med_kit), so other mods can find it.
-- ============================================================

local Gear = require("../../shared/gear")
local Placing = require("../../shared/gear_placing")
local Noises = require("./noises")
local Shared = require("../../shared/traitor")

-- ============================================================
-- 1. Numbers you can change
-- ============================================================
-- Seconds, health points, and volume (0 to 1).

local CHARGE_SECONDS = 20
local SLOW_BEEP_SECONDS = 1
local FAST_BEEP_SECONDS = 0.35
local FAST_BEEPS_FROM = 5
local BEEP_VOLUME = 0.35
local DECOY_SECONDS = 30
local DECOY_SHOT_GAP = 0.14
local DECOY_PAUSE = 2
local DECOY_PAUSE_SPREAD = 3
local DECOY_FIRST_BURST = 1
local DECOY_SOUND = "basic_weapons:rifle_basic_fire"
local MED_KIT_HEALTH = 100
local MED_KIT_STEP = 10
local MED_KIT_REST_SECONDS = 1
local MED_KIT_COLOR = Color.fromHex("#e8e6e1")
local TRACK_SECONDS = 60
local TRACK_REPORT_SECONDS = 0.5
-- How far away a person would hear each, for the bots' ears
-- (modules/noises.luau).
local BEEP_METERS = 9
local DECOY_METERS = 70
local BLAST_METERS = 120

-- If a model's mod isn't installed, the next one is used instead.
local STAND_INS: { [string]: string } = {
    wall_charge = "building_blocks:cube_25cm",
    decoy = "crates:crate_small",
    med_kit = "true:cardboard_box",
}

local function spawnFor(
    tool: string,
    at: vector,
    owner: ServerPlayer,
    isFrozen: boolean
): ServerEntity?
    local options: EntitySpawnOptions = {
        frozen = isFrozen,
        owner = owner,
        tags = { `traitor_{tool}` },
    }
    for _, model in { Placing.PLACED[tool].model, STAND_INS[tool] } do
        local ok, entity = pcall(Entities.spawn, model, at, options)
        if ok then
            return entity
        end
    end
    return nil
end

-- ============================================================
-- 2. The wall charge
-- ============================================================
-- It stays where it was stuck. It beeps once a second, faster for
-- the last 5 seconds, then blows up like a rocket. Breaking it first
-- stops it.

local function countDown(charge: ServerEntity, owner: ServerPlayer, secondsLeft: number)
    if not charge:isValid() then
        return
    end
    if secondsLeft <= 0 then
        local at = charge.position
        charge:destroy()
        local blamed = if owner:isValid() then owner else nil
        Damage.explode({ preset = "rocket", position = at, owner = blamed })
        Noises.make({ kind = "explosion", position = at, meters = BLAST_METERS })
        return
    end
    Sounds.play("charge_beep", {
        position = charge.position,
        volume = BEEP_VOLUME,
        caption = "Beeping",
    })
    Noises.make({ kind = "beep", position = charge.position, meters = BEEP_METERS })
    local wait = if secondsLeft > FAST_BEEPS_FROM then SLOW_BEEP_SECONDS else FAST_BEEP_SECONDS
    Timers.after(wait, function()
        countDown(charge, owner, secondsLeft - wait)
    end)
end

-- "traitor:charge_stuck" { player, x, y, z, seconds } tells the rest
-- of the server where a charge went and how long until it goes off,
-- for a bot that set it to keep clear.
local function stickCharge(owner: ServerPlayer, at: vector): boolean
    local charge = spawnFor("wall_charge", at, owner, true)
    if charge then
        countDown(charge, owner, CHARGE_SECONDS)
        local spot = charge.position
        Messages.post("traitor:charge_stuck", { player = owner.matchId, x = spot.x, y = spot.y, z = spot.z, seconds = CHARGE_SECONDS })
    end
    return charge ~= nil
end

-- ============================================================
-- 3. The decoy
-- ============================================================
-- A short burst of rifle shots every few seconds, for half a minute,
-- from wherever the box is (it can be picked up and moved).

local function burst(decoy: ServerEntity)
    for shot = 0, math.random(1, 3) do
        Timers.after(shot * DECOY_SHOT_GAP, function()
            if decoy:isValid() then
                Sounds.play(DECOY_SOUND, { position = decoy.position, caption = "Gunfire" })
                Noises.make({ kind = "gunshot", position = decoy.position, meters = DECOY_METERS })
            end
        end)
    end
end

local function keepFiring(decoy: ServerEntity, secondsLeft: number)
    if not decoy:isValid() or secondsLeft <= 0 then
        return
    end
    burst(decoy)
    local pause = DECOY_PAUSE + math.random() * DECOY_PAUSE_SPREAD
    Timers.after(pause, function()
        keepFiring(decoy, secondsLeft - pause)
    end)
end

local function setDownDecoy(owner: ServerPlayer, at: vector): boolean
    local decoy = spawnFor("decoy", at, owner, false)
    if decoy then
        local placed = decoy
        Timers.after(DECOY_FIRST_BURST, function()
            keepFiring(placed, DECOY_SECONDS - DECOY_FIRST_BURST)
        end)
    end
    return decoy ~= nil
end

-- ============================================================
-- 4. The med kit
-- ============================================================
-- Anyone can use it (E). Each use heals up to 10, at most once a
-- second each, until 100 has been given out. The health left lives
-- on the kit as "traitor:health_left".

type BodyClip = { player: ServerPlayer?, moment: string, on: boolean? }

local BodyClip: MessageDescriptor<BodyClip> = Messages.define("base:body_clip", {
    player = "player?",
    moment = "string",
    on = "boolean?",
})

local function heal(kit: ServerEntity, player: ServerPlayer, resting: { [string]: boolean })
    local left = kit:getValue("traitor:health_left")
    if type(left) ~= "number" or player.health >= player.maxHealth or resting[player.matchId] then
        return
    end
    resting[player.matchId] = true
    Timers.after(MED_KIT_REST_SECONDS, function()
        resting[player.matchId] = nil
    end)
    local amount = math.min(MED_KIT_STEP, left, player.maxHealth - player.health)
    player.health += amount
    Sounds.play("med_kit_heal", { position = kit.position, caption = "Healing" })
    local drinking: BodyClip = { player = player, moment = "drink" }
    Messages.post(BodyClip, drinking)
    if left - amount <= 0 then
        kit:destroy()
    else
        kit:setValue("traitor:health_left", left - amount)
    end
end

local function setDownMedKit(owner: ServerPlayer, at: vector): boolean
    local kit = spawnFor("med_kit", at, owner, false)
    if not kit then
        return false
    end
    local placed = kit
    placed.color = MED_KIT_COLOR
    placed.usable = true
    placed.useText = "Heal"
    placed:setValue("traitor:health_left", MED_KIT_HEALTH)
    local resting: { [string]: boolean } = {}
    placed.used:connect(function(player)
        heal(placed, player, resting)
    end)
    return true
end

-- ============================================================
-- 5. The tracker dart
-- ============================================================
-- Twice a second for a minute, only the shooter's game is told where
-- the darted player is. A new dart moves the mark to whoever it hit.
-- "traitor:tracking" { player, target, seconds } is posted on the
-- server too, so a bot inspector knows what its game would show.

local newestDart: { [string]: number } = {}

local function track(shooter: ServerPlayer, target: ServerPlayer)
    local dart = (newestDart[shooter.matchId] or 0) + 1
    newestDart[shooter.matchId] = dart
    local reportsLeft = TRACK_SECONDS / TRACK_REPORT_SECONDS
    Messages.post("traitor:tracking", { player = shooter.matchId, target = target.matchId, seconds = TRACK_SECONDS })
    local function report()
        local isNewest = newestDart[shooter.matchId] == dart
        if not isNewest or reportsLeft <= 0 or not shooter:isValid() or not target:isValid() then
            return
        end
        reportsLeft -= 1
        Net.sendTo(Gear.Tracked, shooter, {
            matchId = target.matchId,
            name = target.name,
            position = target.position,
            seconds = math.ceil(reportsLeft * TRACK_REPORT_SECONDS),
        })
        Timers.after(TRACK_REPORT_SECONDS, report)
    end
    report()
end

-- ============================================================
-- 6. When the round is over
-- ============================================================
-- Gear belongs to its round. Once the round stops playing, darts stop
-- reporting (where people are is secret again in the next round, and
-- the shooter may be a traitor by then), and charges, decoys and med
-- kits are taken away before they go off or fire in the next round.

local PLACED_TAGS = { "traitor_wall_charge", "traitor_decoy", "traitor_med_kit" }

Messages.listen("traitor:phase", function(data: any)
    if data.phase == Shared.PLAYING then
        return
    end
    table.clear(newestDart)
    for _, tag in PLACED_TAGS do
        for _, placed in Entities.withTag(tag) do
            placed:destroy()
        end
    end
end)

return table.freeze({
    stickCharge = stickCharge,
    setDownDecoy = setDownDecoy,
    setDownMedKit = setDownMedKit,
    track = track,
})
