--!strict

-- A shockwave at the front of the pile of crates. Everything within 5 m is thrown away from it,
-- hardest close in. Players in reach are pushed too: list any to leave alone in ignore.
local pushed = Physics.push({ position = vector.create(0, 0.3, -5.4), radius = 5, strength = 60 })
Log.info(`The shockwave pushed {#pushed} things`)
