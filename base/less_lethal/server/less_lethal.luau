--!strict

local Shared = require("../shared/less_lethal")

-- ============================================================
-- A beanbag hit
-- ============================================================
-- The shot does a little damage like any other. When it hits a
-- person, a player or a character, we also post "less_lethal:hit"
-- { entity, player }: who was hit, and who fired. The people mod
-- knocks the fight out of them, and turns them toward the shooter.

Weapons.onFire(Shared.Beanbag, function(shot)
    local hit = shot:hitscan({ spread = if shot.isAiming then 0.5 else 1.5 })
    if hit and hit.entity and Entities.personOf(hit.entity) then
        Messages.post("less_lethal:hit", { entity = hit.entity.id, player = shot.player.matchId })
    end
end)
