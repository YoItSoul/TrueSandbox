--!strict

-- The ammo in the gun you hold, in the bottom right corner. A shot or a reload sends no event,
-- so the count is read each frame, but only while you hold a gun that uses ammo.

local count = UI.label({ anchor = "bottom_right", offset = { x = -32, y = -32 }, text = "", role = "heading", visible = false })

local function heldGun(): Weapon?
    if not LocalPlayer:isValid() or not LocalPlayer.isAlive then
        return nil
    end
    local weapon = LocalPlayer.activeWeapon
    return if weapon and weapon.magazineSize > 0 then weapon else nil
end

local frameListener: Connection? = nil

-- The first frame without a gun hides the count and stops.
local function everyFrame()
    local gun = heldGun()
    count.visible = gun ~= nil
    if gun then
        count.text = `{gun.ammo} / {gun.reserveAmmo}`
    elseif frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function followGun()
    if heldGun() and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

Events.ActiveWeaponChanged:connect(function(player)
    if LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId then
        followGun()
    end
end)
Events.LocalPlayerSpawned:connect(followGun)
-- You may join, or this mod may reload, with a gun already out.
followGun()
