--!strict

-- Ask Base's soldiers mod for a friendly soldier and an enemy one, facing the camera. In
-- separate squads, so they don't learn about each other from their sides' squads.
Messages.post("soldiers:spawn", { x = -0.8, y = 0, z = -4, tactic = "friendly", facing = 180, squad = "left" })
Messages.post("soldiers:spawn", { x = 0.8, y = 0, z = -4, tactic = "assault", facing = 180, squad = "right" })
