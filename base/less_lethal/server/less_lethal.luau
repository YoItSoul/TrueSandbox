--!strict

local Shared = require("../shared/less_lethal")

-- ============================================================
-- A beanbag hit
-- ============================================================
-- The shot does a little damage like any other. On top of that we
-- post "less_lethal:hit" { entity, player }, so the people mod can
-- knock the fight out of whoever was hit.

Weapons.onFire(Shared.Beanbag, function(shot)
    local hit = shot:hitscan({ spread = if shot.isAiming then 0.5 else 1.5 })
    if hit and hit.entity then
        Messages.post("less_lethal:hit", { entity = hit.entity.id, player = shot.player.matchId })
    end
end)
