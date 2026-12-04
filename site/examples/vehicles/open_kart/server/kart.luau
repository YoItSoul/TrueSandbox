--!strict

-- A kart with someone at the wheel. A player who gets in with the vehicles
-- mod has their feet put on the pedals for them; a character needs it done.
local kart = Entities.spawn("open_kart:kart", vector.create(0, 0.05, -3.5), { frozen = true })
local driver = Characters.spawn(vector.create(1.5, 0, -2), { name = "Driver" })
driver:sit(kart)
Animation.reach(driver, "leftFoot", { entity = kart, point = "pedal_l" })
Animation.reach(driver, "rightFoot", { entity = kart, point = "pedal_r" })
