--!strict

-- ============================================================
-- Emergency lights: what both sides need to know
-- ============================================================
-- The driver's keys ask the server for something, and the server
-- decides: it checks they drive, asks the other mods whether they may
-- (emergency_lights:using), and then sets the vehicle's lights and
-- plays its sounds, which everyone near sees and hears.
-- ============================================================

-- "stage" moves to the next stage, and from the last back to off.
-- "tone" changes the siren's tone.
local Ask: NetDescriptor<{ what: string }> = Net.define("emergency_lights_ask", {
    what = "string",
})

-- "manual" winds the siren up by hand, and "horn" sounds the air horn,
-- each while the key is held: down when pressed, not when let go.
local Hold: NetDescriptor<{ what: string, down: boolean }> = Net.define("emergency_lights_hold", {
    what = "string",
    down = "boolean",
})

-- Why the server said no, for the driver's game to show.
local Refused: NetDescriptor<{ reason: string }> = Net.define("emergency_lights_refused", {
    reason = "string",
})

-- The siren tones, in the order the tone key goes through them. Each
-- is a looping sound of ours, "emergency_lights:<tone>".
local TONES = table.freeze({ "wail", "yelp", "phaser", "hilo" })

return table.freeze({
    Ask = Ask,
    Hold = Hold,
    Refused = Refused,
    TONES = TONES,
})
