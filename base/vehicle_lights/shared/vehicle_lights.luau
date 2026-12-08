--!strict

-- ============================================================
-- Vehicle lights: what both sides need to know
-- ============================================================
-- The driver's keys ask the server to switch a light: the headlights,
-- a blinker, or the hazards. The server decides (only a driver can
-- switch them) and sets the vehicle's lights, which every player's
-- game draws. Brake and reverse lights need no key: the server works
-- them out from how the vehicle is driven.
-- ============================================================

-- "head", "left", "right" or "hazard". Asking for a blinker that's
-- already on turns it off.
local Switch: NetDescriptor<{ light: string }> = Net.define("vehicle_lights_switch", {
    light = "string",
})

-- The names a vehicle's models.toml gives its lights, so this mod can
-- find them. A vehicle has whichever of them its maker added.
local Names = table.freeze({
    head = "head", -- the headlights, on with the key
    tail = "tail", -- the rear lights, on with the headlights
    brake = "brake", -- on while braking
    reverse = "reverse", -- on while backing up
    left = "blink_l", -- the left blinkers
    right = "blink_r", -- the right blinkers
})

return table.freeze({
    Switch = Switch,
    Names = Names,
})
