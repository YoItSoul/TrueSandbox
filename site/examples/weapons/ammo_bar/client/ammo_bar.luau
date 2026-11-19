--!strict

-- Rounds left in the weapon in your hands, out of the rifle's 30.
UI.bar({ anchor = "bottom_right", value = LocalPlayer.bind.ammo, max = 30 })
