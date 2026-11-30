--!strict

-- ============================================================
-- Traitor: using gear
-- ============================================================
-- Bought gear waits with your weapons until you take it out. Then
-- left click uses it:
--
--   wall charge   -> sticks to the wall or floor you look at, close by
--   decoy         -> set down where you look, or in front of you
--   med kit       -> set down where you look, or in front of you
--   tracker dart  -> shoots a dart; whoever it hits is tracked
--
-- Your game only sends the click, as with any weapon. The server
-- works out the spot from where it knows you're looking
-- (shared/gear_placing.luau), so a cheat can't put gear anywhere
-- else. A tool is used up only when it worked: with nothing close
-- enough, you keep it and get a short hint. What placed gear does
-- next is in server/modules/gear_items.luau.
-- ============================================================

local Gear = require("../shared/gear")
local GearWeapons = require("../shared/gear_weapons")
local Placing = require("../shared/gear_placing")
local Items = require("./modules/gear_items")

-- How long an empty dart gun stays in your hands before it's gone,
-- so the shot can finish.
local EMPTY_DART_GUN_SECONDS = 0.4

local function sayCantUse(player: ServerPlayer, text: string)
    Net.sendTo(Gear.CantUse, player, { text = text })
end

-- ============================================================
-- 1. Tools that put something down
-- ============================================================
-- `put` places the thing and says whether it worked. Only a press of
-- left click counts, not letting go, and only a player's (bots too):
-- characters don't set gear down. Only the wall charge can find no spot: the others go
-- on the floor in front of you.

type Put = (owner: ServerPlayer, at: vector) -> boolean

local function useToPlace(tool: WeaponDescriptor, put: Put)
    Weapons.onAction(tool, function(person, action, isDown)
        if action ~= "fire" or not isDown or typeof(person) == "Character" then
            return
        end
        local player = person :: ServerPlayer
        if not player.isAlive then
            return
        end
        local spot = Placing.spotFor(tool.name, player)
        if not spot then
            sayCantUse(player, Placing.OUT_OF_REACH)
        elseif put(player, spot) then
            player:removeWeapon(tool)
        else
            sayCantUse(player, "You can't put it there")
        end
    end)
end

useToPlace(GearWeapons.WallCharge, Items.stickCharge)
useToPlace(GearWeapons.Decoy, Items.setDownDecoy)
useToPlace(GearWeapons.MedKit, Items.setDownMedKit)

-- ============================================================
-- 2. The tracker dart
-- ============================================================
-- A straight, harmless shot. Hitting a player starts tracking them
-- for the shooter. A miss uses the dart all the same.

Weapons.onFire(GearWeapons.TrackerDart, function(shot)
    local hit = shot:hitscan({ damage = 0 })
    if typeof(shot.player) == "Character" then
        return
    end
    local shooter = shot.player :: ServerPlayer
    local target = if hit and hit.entity then Players.fromEntity(hit.entity) else nil
    if target and target ~= shooter then
        Items.track(shooter, target)
    end
end)

Events.WeaponDryFired:connect(function(player, weapon)
    if weapon.name ~= GearWeapons.TrackerDart.name or weapon.reserveAmmo > 0 then
        return
    end
    Timers.after(EMPTY_DART_GUN_SECONDS, function()
        if weapon:isValid() and weapon.ammo == 0 then
            player:removeWeapon(weapon)
        end
    end)
end)
