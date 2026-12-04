--!strict

-- Each soldier in the spawn menu is a kind of entity. The server says
-- what it does (server/soldiers.luau); defining it here too, by the
-- same name, lets this game's spawn menu list it.
local Kinds = require("../shared/kinds")

for _, tactic in Kinds.TACTICS do
    Entities.define(tactic, { model = Kinds.STAND_IN })
end
Kinds.listInSpawnMenu()
