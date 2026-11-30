--!strict

-- Each drone is a kind of entity. The server says what it does
-- (server/drones.luau); defining it here too, by the same name, lets
-- this game's spawn menu list it (shared/drones.luau).
local Kinds = require("../shared/drones")

for _, kind in Kinds.KINDS do
    if Kinds.isBuildable(kind) then
        Entities.define(kind.id, { model = kind.body })
    end
end
Kinds.listInSpawnMenu()
