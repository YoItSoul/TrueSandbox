--!strict

-- ============================================================
-- Freedoms
-- ============================================================
-- Sandbox is for building, so everyone may fly through walls
-- (noclip, N or /noclip), as in other sandbox games. Turning off
-- damage to yourself (god) is there too, but off until the host
-- ticks it: a server where nobody can be hurt is the host's call,
-- not ours.
--
-- These are only Sandbox's defaults. The host's tick boxes on the
-- hosting card, and [freedoms] in server.toml, beat them: a
-- server can say noclip = "nobody", god = "everyone", or "vip"
-- for a role.
-- ============================================================

Freedoms.setDefault("noclip", "everyone")
