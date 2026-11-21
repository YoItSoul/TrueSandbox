--!strict

-- ============================================================
-- Traitor: the round on the player's Discord
-- ============================================================
-- Under the game's own "Traitor on Foundry", Discord shows how the
-- round is going, like "Round 3 · 4 alive". Alive counts everyone
-- whose body hasn't been found, which every player knows, so the
-- line never gives away a death the living haven't seen. The game
-- decides whether Discord shows anything at all (the player's
-- settings), and a mod only ever sets this one line.
-- ============================================================

local Shared = require("../shared/traitor")

local CHECK_SECONDS = 2

local phase = Shared.WAITING
local round = 0

local function aliveCount(): number
    local alive = 0
    for _, player in Players.all() do
        if player:getValue("traitor:status") == "Alive" then
            alive += 1
        end
    end
    return alive
end

local function line(): string
    if phase == Shared.PLAYING then
        return `Round {round} · {aliveCount()} alive`
    elseif phase == Shared.PREPARING then
        return `Round {round} is about to start`
    elseif phase == Shared.OVER then
        return `Round {round} is over`
    elseif phase == Shared.WARM_UP then
        return "Warming up for the next round"
    end
    return "Waiting for more players"
end

local shown = ""

local function show()
    local now = line()
    if now ~= shown then
        shown = now
        Session.setPresence({ state = now })
    end
end

Net.listen(Shared.Round, function(data)
    phase = data.phase
    round = data.round
    show()
end)

Timers.every(CHECK_SECONDS, show)
