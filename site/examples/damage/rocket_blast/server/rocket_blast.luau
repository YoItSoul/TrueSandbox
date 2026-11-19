--!strict

-- A rocket's blast just behind the pile of crates throws the crates and bottles toward you.
-- The player stands far away, so nobody is hurt.
Damage.explode({ preset = "rocket", position = vector.create(0, 0.05, -6.7) })
