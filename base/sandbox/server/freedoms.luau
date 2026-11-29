--!strict

-- ============================================================
-- Freedoms
-- ============================================================
-- Sandbox is for building, so everyone may fly through walls
-- (noclip) and turn off damage to themselves (god), as in other
-- sandbox games. Players switch them with a key or /noclip and
-- /god (Base does that part).
--
-- These are only Sandbox's defaults. The host's tick boxes on the
-- hosting card, and [freedoms] in server.toml, beat them: a
-- server can say noclip = "nobody", or "vip" for a role.
-- ============================================================

Freedoms.setDefault("noclip", "everyone")
Freedoms.setDefault("god", "everyone")
