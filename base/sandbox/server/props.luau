--!strict

-- ============================================================
-- Sandbox: how many props each player may have out
-- ============================================================
-- Everyone may have 150 things out at once (anything they own: props,
-- ragdolls, balloons, thrusters, cameras). It's a limit
-- (Permissions.defineLimit), "sandbox:props", so a host gives a rank
-- or a role more, or less, in admin.toml:
--
--   [ranks.builder]
--   limits = { "sandbox:props" = 400 }
--
-- A player gets the most their rank or any of their roles gives.
-- One check says whether there's room, and the same sentence goes
-- out however something arrives:
--
--   - from the spawn menu, the spawn is refused before anything
--     appears (Events.SpawnRequested);
--   - from the tool gun or any other mod, a thing that takes someone
--     past their limit is removed as it appears (Events.EntitySpawned),
--     so a tool can't get round it.
--
-- Undoing or removing something makes room again.
--
-- Each player's own game is told how many things they have out (the
-- value "sandbox:propsOut", for them alone), so the spawn menu can
-- show "12 of 150 props." beside its limit (player:limit there).
-- ============================================================

local PROPS = Permissions.defineLimit("props", {
    description = "How many things each player may have out at once.",
    default = 150,
})

-- At most one sentence a second for each player, so a burst of
-- refused things says it once.
local TOLD_EVERY_SECONDS = 1

local lastTold: { [string]: number } = {}

local function sentence(count: number): string
    return `You have {count} props out, the most you may have here. Undo or remove some first.`
end

-- How many more things the player may have out: 0 or less means none.
local function room(player: ServerPlayer): (number, number)
    local count = Entities.countOwnedBy(player)
    return player:limit(PROPS) - count, count
end

local function tell(player: ServerPlayer, text: string)
    local now = Timers.now()
    if now - (lastTold[player.matchId] or -math.huge) >= TOLD_EVERY_SECONDS then
        lastTold[player.matchId] = now
        Messages.post("chat:tell", { matchId = player.matchId, text = text })
    end
end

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
    local left, count = room(player)
    if left <= 0 then
        request.allowed = false
        request.reason = sentence(count)
    end
end)

-- Something a player owns arrived some other way. It already counts,
-- so it's too many when there's less than no room.
Events.EntitySpawned:connect(function(entity)
    local owner = if entity:isValid() then entity.owner else nil
    if not owner then
        return
    end
    local left = room(owner)
    if left < 0 then
        entity:destroy()
        tell(owner, sentence(Entities.countOwnedBy(owner) - 1))
    end
end)

Events.PlayerLeft:connect(function(player)
    lastTold[player.matchId] = nil
end)

-- Twice a second is soon enough for a line in a menu, and a value
-- that didn't change isn't sent again.
local COUNT_EVERY_SECONDS = 0.5
local OUT_KEY = "sandbox:propsOut"
local OWN_GAME_ONLY: ValueOptions = { visibleTo = "owner" }

Timers.every(COUNT_EVERY_SECONDS, function()
    for _, player in Players.all() do
        local count = Entities.countOwnedBy(player)
        if player:getValue(OUT_KEY) ~= count then
            player:setValue(OUT_KEY, count, OWN_GAME_ONLY)
        end
    end
end)
