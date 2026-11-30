--!strict

-- ============================================================
-- Sandbox: how many props each player may have out
-- ============================================================
-- Everyone may have 150 things out at once (anything they own: props,
-- ragdolls, balloons, thrusters). It's a limit (Permissions.defineLimit),
-- "sandbox:props", so a host gives a rank or a role more, or less, in
-- admin.toml:
--
--   [ranks.builder]
--   limits = { "sandbox:props" = 400 }
--
-- A player gets the most their rank or any of their roles gives. A
-- spawn past it is refused with a sentence, and undoing or removing
-- something makes room again.
-- ============================================================

local PROPS = Permissions.defineLimit("props", {
    description = "How many things each player may have out at once.",
    default = 150,
})

-- Only players have a limit. A character a mod spawns things for
-- isn't counted.
local function playerOf(person: Person): ServerPlayer?
    local matchId = (person :: any).matchId
    return if type(matchId) == "string" then Players.get(matchId) else nil
end

Events.SpawnRequested:connect(function(request)
    local player = if request.allowed then playerOf(request.player) else nil
    if not player then
        return
    end
    local most = player:limit(PROPS)
    local count = #Entities.ownedBy(player)
    if count >= most then
        request.allowed = false
        request.reason = `You have {count} props out, the most you may have here. Undo or remove some first.`
    end
end)
