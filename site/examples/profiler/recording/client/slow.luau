--!strict

-- Something slow every frame: counting up a long sum for no reason.
-- The profiler window's Record finds it, and its loop's first line.
local function addUp(count: number): number
    local total = 0
    for index = 1, count do
        total += math.sqrt(index)
    end
    return total
end

local function quick(): number
    return 1
end

Events.Update:connect(function()
    addUp(40000)
    quick()
end)

-- Show the profiler window and start recording, as its Record
-- button does.
Messages.post("profiler:record", { on = true })
