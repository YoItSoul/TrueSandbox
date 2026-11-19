--!strict

-- ============================================================
-- Door sounds
-- ============================================================
-- The sounds doors make. Another mod can swap any of them for its own with
-- "doors:sounds" { open, close, burst, locked, shutterRoll, shutterStop }
-- (full ids like "my_mod:creaky_door"); the licensed build swaps in
-- recorded doors this way. burst plays when a door's lock is shot out
-- and it flies open. shutterRoll repeats for as long as a roll-up door
-- moves, and shutterStop plays when it gets to the top or bottom. A mod
-- that loads before this one hears "doors:ready" when it's time to send
-- them.
local sounds = {
    open = "door_open",
    close = "door_close",
    burst = "door_burst",
    locked = "door_locked",
    shutterRoll = "shutter_roll",
    shutterStop = "shutter_stop",
}

Messages.listen("doors:sounds", function(data: any)
    if type(data) ~= "table" then
        return
    end
    for key in sounds do
        if type(data[key]) == "string" and data[key] ~= "" then
            sounds[key] = data[key]
        end
    end
end)

-- Mods loaded before this one hear it's time to send theirs.
Messages.post("doors:ready", nil)

return sounds
