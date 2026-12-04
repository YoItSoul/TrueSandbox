--!strict

-- Base's soldiers mod does the fighting: ask it for a rifleman behind the training yard's big
-- crates. It finds the low cover by itself, crouches behind it, and stands up to fire at you.
Messages.post("soldiers:spawn", { x = 7.5, y = 0, z = 10, tactic = "rifleman", facing = 0 })
