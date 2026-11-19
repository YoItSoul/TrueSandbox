--!strict

local Shared = require("../shared/stun_grenade")

-- ============================================================
-- 1. Numbers you can change
-- ============================================================
-- A game mode, or any other server mod, changes these without
-- touching this file:
--
--   Messages.post("stun_grenade:setup", { fuseSeconds = 3, blindSeconds = 8 })
--
-- Any you leave out stay as they were. A number outside its range
-- is left as it was, and one line in the log says so.

local settings = {
    fuseSeconds = 1.5, -- How long after the throw it goes off (0.1 to 10).
    throwSpeed = 12, -- How fast it leaves your hand, in meters a second (1 to 50).
    blindRange = 12, -- Meters. Farther than this, the flash doesn't blind (1 to 100).
    -- The longest white-out, in seconds, for someone right beside it
    -- and looking at it (0.5 to 30). Weaker hits fade sooner.
    blindSeconds = 5,
}

-- Even the weakest hit blinds for a fifth of the longest white-out.
local SHORTEST_SHARE = 0.2

-- Each number is taken only if it's a number in its range. Those that
-- aren't are named in one line of the log, so whoever made the game
-- mode can see why nothing changed.
Messages.takeSettings("stun_grenade:setup", settings, {
    ranges = {
        fuseSeconds = { min = 0.1, max = 10 },
        throwSpeed = { min = 1, max = 50 },
        blindRange = { min = 1, max = 100 },
        blindSeconds = { min = 0.5, max = 30 },
    },
})

-- ============================================================
-- 2. Who saw it
-- ============================================================
-- The flash only reaches eyes it has a clear line to. Looking right
-- at it is worse than having your back to it.

local function strengthFor(player: ServerPlayer, at: vector): number
    local toward = player.eyePosition - at
    local distance = vector.magnitude(toward)
    if distance > settings.blindRange or distance < 0.01 then
        return if distance < 0.01 then 1 else 0
    end
    local hit = Physics.raycast(at, toward / distance, { range = distance })
    local blocker = if hit and hit.entity then Players.fromEntity(hit.entity) else nil
    if hit and hit.entity and blocker ~= player then
        return 0
    end
    local facing = math.max(0, vector.dot(player.lookDirection, -toward / distance))
    return (1 - distance / settings.blindRange) * (0.4 + 0.6 * facing)
end

-- The stronger the hit, the longer the white-out takes to fade.
local function blindSecondsFor(strength: number): number
    return settings.blindSeconds * math.lerp(SHORTEST_SHARE, 1, strength)
end

-- ============================================================
-- 3. The bang
-- ============================================================
-- Everyone hears it. The people mod listens for
-- "stun_grenade:bang" { x, y, z, player } and stuns whoever was near.

-- The thrower is a player, or a character (bots and suspects throw too).
local function bang(at: vector, thrower: Person)
    Effects.play("stun_bang", at)
    Sounds.play("stun_bang", { position = at, caption = "Stun grenade bang" })
    for _, player in Players.all() do
        local strength = strengthFor(player, at)
        if strength > 0 then
            Net.sendTo(Shared.Blinded, player, { strength = strength, seconds = blindSecondsFor(strength) })
        end
    end
    local matchId = if typeof(thrower) == "Character" then "" else (thrower :: ServerPlayer).matchId
    Messages.post("stun_grenade:bang", { x = at.x, y = at.y, z = at.z, player = matchId })
end

Weapons.onFire(Shared.StunGrenade, function(shot)
    local thrown = shot:throw({ model = "basic_weapons:grenade_basic", speed = settings.throwSpeed, spin = 400 })
    local thrower = shot.player
    Timers.after(settings.fuseSeconds, function()
        if thrown:isValid() then
            local at = thrown.position
            thrown:destroy()
            bang(at, thrower)
        end
    end)
end)
