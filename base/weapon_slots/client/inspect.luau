--!strict

-- ============================================================
-- Inspecting your weapon
-- ============================================================
-- Press I (D-pad Up on a controller) to turn the gun in your hands
-- over and look at it. The gun only does it when it's ready: not
-- while it's drawn, reloading, firing, or aimed. A shot, a reload,
-- or aiming stops it. Only you see it.
--
-- It's a key like any other, so players can change it on the Keys
-- page, and a game mode can give it another default the same way it
-- does for any key.
-- ============================================================

local inspect = Input.action("weapon_inspect", {
    keys = { "I" },
    buttons = { "DpadUp" },
    title = "Inspect weapon",
    category = "Weapons",
})

inspect.pressed:connect(function()
    Weapons.inspect()
end)
