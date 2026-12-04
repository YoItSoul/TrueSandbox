--!strict

local NAME = Tools.define("magnet", {
    title = "Magnet",
    category = "Physics",
    hint = "Click an object to pull the things near it in; right click pushes them away",
    catches = 1,
    aims = "entities",
    rightClick = true,
    settings = {
        { id = "pull", title = "Pull", kind = "number", min = 1, max = 20, step = 1, default = 5, unit = "m/s" },
        { id = "reach", title = "Reach", kind = "number", min = 1, max = 10, step = 0.5, default = 4, unit = "m" },
    },
})

return table.freeze({ NAME = NAME })
