--!strict

-- The spike strip, in the spawn menu under Props. The server lets
-- down the tyres that roll over it (server/spike_strip.luau).
local MODEL = "spike_strip"

Spawnlist.add({ id = MODEL, category = "Props", name = "Spike strip", spawns = MODEL })

return table.freeze({ MODEL = MODEL })
