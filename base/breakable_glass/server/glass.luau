--!strict

-- ============================================================
-- Breakable glass
-- ============================================================
-- Anything tagged "glass" (every pane from this mod, and the panes
-- maps put in their windows) shatters when a shot hits it: a burst
-- of shards and the sound of breaking glass, and the pane is gone, so
-- the next shot goes through.

local GLASS = "glass"
local SHATTER = "breakable_glass:glass_shatter"
local BREAK_SOUND = "breakable_glass:glass_break"

local function shatter(pane: ServerEntity, at: vector)
    if not pane:isValid() or not pane:hasTag(GLASS) then
        return
    end
    Effects.play(SHATTER, at)
    Sounds.play(BREAK_SOUND, { position = at, caption = "Glass breaks" })
    pane:destroy()
end

local function onShot(hit: ServerRaycastHit?)
    local pane = if hit then hit.entity else nil
    if pane and hit then
        shatter(pane, hit.point)
    end
end

Events.WeaponFired:connect(function(_player, _weapon, hit)
    onShot(hit)
end)

Events.CharacterFired:connect(function(_character, _weapon, hit)
    onShot(hit)
end)

-- Panes spawned from the spawn menu are glass too. Another mod may
-- have destroyed one the moment it spawned.
Events.EntitySpawned:connect(function(entity)
    if not entity:isValid() then
        return
    end
    if string.find(entity.model, "breakable_glass:pane_", 1, true) == 1 and not entity:hasTag(GLASS) then
        entity:addTag(GLASS)
    end
end)
