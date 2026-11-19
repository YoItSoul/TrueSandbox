--!strict

-- A player's game only knows its own permissions, and never who may act on whom,
-- so Permissions.has takes no target there.
Permissions.has(LocalPlayer, "admin:kick", LocalPlayer)
