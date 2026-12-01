--!strict

-- A guard holds Base's rifle. The rifle's model has a hand_l point
-- under its handguard, so the left hand goes there by itself.
local guard = Characters.spawn(vector.create(0, 0, -3), { name = "Guard", model = "bodies:robot" })
guard:lookAt(vector.create(0, 1.4, 0))
guard:equip(guard:giveWeapon("basic_weapons:rifle_basic"))
