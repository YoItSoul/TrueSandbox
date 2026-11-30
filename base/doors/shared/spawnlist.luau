--!strict

-- Required by server/doors.luau once the door kind is defined, so
-- the spawn menu spawns the kind, and by client/doors.luau.
Spawnlist.add({ id = "door", category = "Building", name = "Door", spawns = "door" })

return true
