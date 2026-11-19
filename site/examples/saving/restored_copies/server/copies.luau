--!strict

-- A little build: a red crate welded on top of two others. Save it, then put it down twice
-- more beside it, each turned a little more. Each copy keeps its welds and its paint.
local left = Entities.spawn("crate_small", vector.create(-7.3, 0.275, -1))
local right = Entities.spawn("crate_small", vector.create(-6.7, 0.275, -1))
local top = Entities.spawn("crate_small", vector.create(-7, 0.785, -1))
top.color = Color.new(0.85, 0.2, 0.2)
Physics.weld(left, top)
Physics.weld(right, top)

local saved = Entities.save({ left, right, top })
for copy = 1, 2 do
    local result = Entities.restore(saved, {
        position = vector.create(-7 + copy * 2, 0.025, -1),
        rotation = vector.create(0, copy * 30, 0),
    })
    if result.problem then
        Log.warn(result.problem)
    end
end
