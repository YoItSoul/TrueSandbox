--!strict

-- ============================================================
-- Freedoms: the keys
-- ============================================================
-- N switches noclip and nothing switches god until a player picks
-- a key for it on the Keys page (Input.action makes both). The
-- press only asks: the server checks this server lets them, turns
-- it on or off, and says so in chat (server/freedoms.luau).
--
-- Noclip isn't on V as in other sandbox games, because V is
-- Base's talk key, and a talk key can't share its key.
-- ============================================================

local Shared = require("../shared/base")

local CATEGORY = "Moving"

local KEYS: { { name: string, label: string, keys: { KeyName } } } = {
    { name = "noclip", label = "Noclip", keys = { "N" } },
    { name = "god", label = "God", keys = {} },
}

for _, key in KEYS do
    local action =
        Input.action(key.name, { keys = key.keys, label = key.label, category = CATEGORY })
    action.pressed:connect(function()
        Net.send(Shared.SwitchFreedom, { name = key.name })
    end)
end
