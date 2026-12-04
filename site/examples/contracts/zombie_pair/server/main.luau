--!strict

-- Ask Base's zombies mod for a walker and a runner. They rise out of the ground and go for the
-- nearest player they notice.
Messages.post("zombies:spawn", { x = -1.5, y = 0, z = -6, kind = "walker", facing = 180 })
Messages.post("zombies:spawn", { x = 2, y = 0, z = -14, kind = "runner", facing = 180 })
