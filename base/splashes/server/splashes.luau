--!strict

-- ============================================================
-- Splashes
-- ============================================================
-- When something comes down into water fast enough (Events.WaterEntered),
-- a splash goes up where it broke the surface, with its sound: bigger the
-- heavier it is and the faster it fell. A person jumping in makes a big
-- one, a dropped bottle a little plop.
--
-- Another mod can turn splashes off with "splashes:setup" { enabled =
-- false }, or swap the sounds with { small = "my_mod:plop", big =
-- "my_mod:sploosh" } (the licensed build swaps in recorded splashes this
-- way); "" for a sound means none. Any left out stay as they were, and
-- a value that doesn't fit is named in one line of the log. A mod that
-- loads before this one hears "splashes:ready" when it's time to send
-- them.

local settings = {
    enabled = true,
    small = "splash_small",
    big = "splash_big",
}

-- How much a splash grows with the weight that made it: a 75 kg person
-- jumping in from a meter or so is a full splash. Size goes with the cube
-- root of weight (how wide the thing is), so a 5 kg crate still makes a
-- splash you can see.
local FULL_SPLASH_KG = 75
local FULL_SPLASH_SPEED = 5
local SMALLEST, BIGGEST = 0.5, 1.6
-- Splashes this big or bigger use the big sound.
local BIG_FROM = 0.9

Messages.takeSettings("splashes:setup", settings)

-- Mods loaded before this one hear it's time to send their sounds.
Messages.post("splashes:ready", nil)

Events.WaterEntered:connect(function(thing, at, speed)
    if not settings.enabled then
        return
    end
    local width = (math.max(thing.mass, 0) / FULL_SPLASH_KG) ^ (1 / 3)
    local strength = math.clamp(width * speed / FULL_SPLASH_SPEED, SMALLEST, BIGGEST)
    Effects.play("splash", at, { scale = strength })
    local sound = if strength >= BIG_FROM then settings.big else settings.small
    if sound ~= "" then
        Sounds.play(sound, { position = at, volume = math.min(strength, 1), caption = "Splash" })
    end
end)
