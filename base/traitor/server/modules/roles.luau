--!strict

-- ============================================================
-- Traitor: who is what this round
-- ============================================================
-- Kept on the server only. Each player's own role is also a value only
-- they can see ("traitor:role"), the inspector is a value everyone
-- sees ("traitor:inspector"), and traitors are told who the other
-- traitors are by message. Nobody's game learns anyone else's role
-- until the round is over.

local Roles = {}

Roles.CREW = "crew"
Roles.TRAITOR = "traitor"
Roles.INSPECTOR = "inspector"

-- By user id, for the players in this round.
local roles: { [string]: string } = {}

function Roles.of(matchId: string): string?
    return roles[matchId]
end

function Roles.all(): { [string]: string }
    return roles
end

function Roles.set(all: { [string]: string })
    roles = all
end

function Roles.clear()
    roles = {}
end

-- Traitors are on one side; the crew and the inspector on the other.
function Roles.sideOf(role: string?): string?
    if role == nil then
        return nil
    end
    return if role == Roles.TRAITOR then Roles.TRAITOR else Roles.CREW
end

return Roles
