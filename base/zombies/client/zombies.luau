--!strict

-- Each zombie in the spawn menu is a kind of entity. The server says
-- what it does (server/zombies.luau); defining it here too, by the
-- same name, lets this game's spawn menu list it. Requiring the kinds
-- also defines the zombies' moves on this game.
local Kinds = require("../shared/kinds")

for _, kind in Kinds.KINDS do
    Entities.define(kind, { model = Kinds.STAND_IN })
end
Kinds.listInSpawnMenu()
