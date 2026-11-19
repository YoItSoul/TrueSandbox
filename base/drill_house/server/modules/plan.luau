--!strict

-- ============================================================
-- Drawing a floor plan from a seed
-- ============================================================
-- A house is a grid of 4 by 4 meter rooms, 2 to 4 across and 2 to
-- 3 deep. We walk the grid from the room behind the front door,
-- opening a door into each room we haven't reached yet, so every
-- room can be reached. Then a few more walls get doors, so there's
-- more than one way around. The same seed always draws the same
-- house.

export type Plan = {
    columns: number,
    rows: number,
    front: number,
    doors: { [string]: boolean },
    facings: { number },
}

local EXTRA_DOOR_CHANCE = 0.3
local FACINGS = { 0, 90, 180, 270 }

local Plan = {}

-- The "minimal standard" generator: exact in Luau's numbers.
local function generator(seed: number): () -> number
    local state = math.max(1, seed % 2147483647)
    return function(): number
        state = (state * 16807) % 2147483647
        return state / 2147483647
    end
end

function Plan.wallBetween(column: number, row: number, otherColumn: number, otherRow: number): string
    if column == otherColumn then
        return `h:{column}:{math.min(row, otherRow)}`
    end
    return `v:{math.min(column, otherColumn)}:{row}`
end

local function neighbours(column: number, row: number, plan: Plan): { { number } }
    local list = {}
    for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
        local c, r = column + step[1], row + step[2]
        if c >= 1 and c <= plan.columns and r >= 1 and r <= plan.rows then
            table.insert(list, { c, r })
        end
    end
    return list
end

local function connectAll(plan: Plan, random: () -> number)
    local reached: { [string]: boolean } = {}
    local function visit(column: number, row: number)
        reached[`{column}:{row}`] = true
        local around = neighbours(column, row, plan)
        for index = #around, 2, -1 do
            local other = 1 + math.floor(random() * index)
            around[index], around[other] = around[other], around[index]
        end
        for _, cell in around do
            if not reached[`{cell[1]}:{cell[2]}`] then
                plan.doors[Plan.wallBetween(column, row, cell[1], cell[2])] = true
                visit(cell[1], cell[2])
            end
        end
    end
    visit(plan.front, plan.rows)
end

local function everyCell(plan: Plan): { { number } }
    local cells = {}
    for column = 1, plan.columns do
        for row = 1, plan.rows do
            table.insert(cells, { column, row })
        end
    end
    return cells
end

local function addExtraDoors(plan: Plan, random: () -> number)
    for _, at in everyCell(plan) do
        for _, cell in neighbours(at[1], at[2], plan) do
            local wall = Plan.wallBetween(at[1], at[2], cell[1], cell[2])
            if not plan.doors[wall] and random() < EXTRA_DOOR_CHANCE then
                plan.doors[wall] = true
            end
        end
    end
end

function Plan.draw(seed: number): Plan
    local random = generator(seed)
    local columns = 2 + math.floor(random() * 3)
    local rows = 2 + math.floor(random() * 2)
    local plan: Plan = {
        columns = columns,
        rows = rows,
        front = 1 + math.floor(random() * columns),
        doors = {},
        facings = {},
    }
    connectAll(plan, random)
    addExtraDoors(plan, random)
    for index = 1, columns * rows * 2 do
        plan.facings[index] = FACINGS[1 + math.floor(random() * #FACINGS)]
    end
    return plan
end

return Plan
