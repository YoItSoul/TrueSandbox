--!strict

-- The Magnet, a tool for Base's tool gun. Defining it here, in
-- shared/, lists it on both sides: the server runs it
-- (server/magnet.luau), and players' games show it in the tool menu
-- with its settings card (client/magnet.luau only needs to require
-- this file). It catches one object, so it works like a whip, and it
-- only catches objects, not the world.

local NAME = Tools.define("magnet", {
    title = "Magnet",
    category = "Physics",
    hint = "Click an object to pull the things near it in; right click pushes them away",
    catches = 1,
    aims = "entities",
    rightClick = true,
    settings = {
        { id = "pull", title = "Pull", kind = "number", min = 1, max = 20, step = 1, default = 5, unit = "m/s", help = "How fast each thing is flung toward the object, or away from it." },
        { id = "reach", title = "Reach", kind = "number", min = 1, max = 10, step = 0.5, default = 4, unit = "m", help = "How far from the object things are pulled." },
    },
})

return table.freeze({ NAME = NAME })
