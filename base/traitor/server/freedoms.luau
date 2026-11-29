--!strict

-- ============================================================
-- Freedoms
-- ============================================================
-- Traitor says nothing about noclip and god, so nobody may use
-- them unless the host lets them (the hosting card's tick boxes,
-- or [freedoms] in server.toml). A host might, for a relaxed
-- warm-up between rounds.
--
-- While a round is on, though, nobody flies through walls or
-- shrugs off a shot, whatever the host ticked: it's the game's
-- own rule, so we lock both, and the engine turns them off and
-- tells each player why. Between rounds they're unlocked again.
-- ============================================================

local Shared = require("../shared/traitor")

local IN_A_ROUND = "Nobody may use it during a round."
local LOCKED = { "noclip", "god" }

Messages.listen("traitor:phase", function(data: any)
    local isRound = data.phase == Shared.PREPARING or data.phase == Shared.PLAYING
    for _, name in LOCKED do
        if isRound then
            Freedoms.lock(name, IN_A_ROUND)
        else
            Freedoms.unlock(name)
        end
    end
end)
