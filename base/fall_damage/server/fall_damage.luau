--!strict

-- ============================================================
-- Fall Damage: landing hard hurts
-- ============================================================
-- Events.PlayerLanded fires when a player touches down after a fall
-- of half a meter or more, with how fast they were coming down.
-- Under safeSpeed nothing happens, so jumps and short drops are
-- free. Over it, the damage grows evenly up to fatalSpeed, which
-- takes all of a player's maxHealth. At the usual numbers, a drop of
-- about 5 m starts to hurt, and one of about 16 m kills.
--
-- Falling into water, climbing, flying, and a seat all start the
-- fall again (the engine sees to that), so none of them hurt.
--
-- A game mode turns this on with includes = ["fall_damage"], and
-- can change the numbers by posting "fall_damage:setup".
-- ============================================================

local settings = {
    safeSpeed = 10,
    fatalSpeed = 18,
}

-- Each number is taken only if it's in its range. Those that aren't
-- are named in one line of the log.
Messages.takeSettings("fall_damage:setup", settings, {
    ranges = {
        safeSpeed = { min = 1, max = 50 },
        fatalSpeed = { min = 2, max = 100 },
    },
})

local DOWN = vector.create(0, -1, 0)

-- The share of maxHealth a landing at this speed takes, from 0 to 1.
-- A fatalSpeed at or under safeSpeed counts as 1 m/s over it.
local function shareAt(speed: number): number
    local fatal = math.max(settings.fatalSpeed, settings.safeSpeed + 1)
    return math.clamp((speed - settings.safeSpeed) / (fatal - settings.safeSpeed), 0, 1)
end

Events.PlayerLanded:connect(function(landed)
    local share = shareAt(landed.speed)
    if share > 0 and landed.player.isAlive then
        Damage.deal(landed.player, share * landed.player.maxHealth, { kind = "fall", direction = DOWN })
    end
end)
