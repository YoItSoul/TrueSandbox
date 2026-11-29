--!strict

-- ============================================================
-- Admin: who is on duty, and who is playing in a round
-- ============================================================
-- Two small lists other parts read, kept here with nothing else so
-- any part can ask without needing the rest.
--
-- On duty: staff who typed duty (or pressed Go on duty in the
-- menu). Everyone joins off duty: off duty, staff play as anyone
-- else. The public player value "admin:on_duty" says so to every
-- player's game: true or false for staff while duty is required,
-- nil for everyone else, so the scoreboard can tag "off duty".
--
-- Playing: the people a round-based game mode says are in its
-- round, from the "round:playing" message ({ players = { matchId,
-- ... } }, an empty list between rounds). Traitor sends it. A game
-- mode of your own sends the same to keep staff in a round from
-- using powers on it (powers_while_playing in admin.toml).
-- ============================================================

local ON_DUTY_VALUE = "admin:on_duty"
local EVERYONE: ValueOptions = { visibleTo = "everyone" }

local onDuty: { [string]: boolean } = {}
local inRound: { [string]: boolean } = {}

local function isOnDuty(player: ServerPlayer): boolean
    return onDuty[player.matchId] == true
end

-- isStaff and isRequired decide what everyone's game is told.
local function show(player: ServerPlayer, isStaff: boolean, isRequired: boolean)
    if not isStaff then
        onDuty[player.matchId] = nil
    end
    local shown: boolean? = if isStaff and isRequired then isOnDuty(player) else nil
    if player:getValue(ON_DUTY_VALUE) ~= shown then
        player:setValue(ON_DUTY_VALUE, shown, EVERYONE)
    end
end

local function set(player: ServerPlayer, isOn: boolean)
    onDuty[player.matchId] = if isOn then true else nil
end

-- Alive and in the round the game mode is playing.
local function isPlaying(player: ServerPlayer): boolean
    return inRound[player.matchId] == true and player.isAlive and not player.isSpectating
end

local function listenToRounds()
    Messages.listen("round:playing", function(data: any)
        table.clear(inRound)
        if type(data) ~= "table" or type(data.players) ~= "table" then
            return
        end
        for _, matchId in data.players do
            if type(matchId) == "string" then
                inRound[matchId] = true
            end
        end
    end)
end

local function forget(player: ServerPlayer)
    onDuty[player.matchId] = nil
end

return table.freeze({
    isOnDuty = isOnDuty,
    set = set,
    show = show,
    isPlaying = isPlaying,
    listenToRounds = listenToRounds,
    forget = forget,
})
