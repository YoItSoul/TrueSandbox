--!strict

-- ============================================================
-- Traitor: sounds the round makes, for bots' ears
-- ============================================================
-- Sounds go straight to players' games, so a bot, which has none,
-- would never hear the decoy's make-believe shots or a charge's beep.
-- The gear says here what it just played, and how far a person would
-- hear it; the bots listen (server/modules/bot_senses.luau). Gunshots
-- come from Events.WeaponFired, so they aren't told here.

export type Noise = { kind: string, position: vector, meters: number }

local listeners: { (noise: Noise) -> () } = {}

local Noises = {}

-- kind is "gunshot", "beep", or "explosion".
function Noises.make(noise: Noise)
    for _, listener in listeners do
        listener(noise)
    end
end

function Noises.listen(listener: (noise: Noise) -> ())
    table.insert(listeners, listener)
end

return Noises
