--!strict

-- A rocket's explosion beside the pile of crates every three seconds. It's only a picture:
-- nothing is hurt or pushed.
Timers.every(3, function()
    Effects.play("explosion_rocket", vector.create(3, 0.05, -6))
end)
