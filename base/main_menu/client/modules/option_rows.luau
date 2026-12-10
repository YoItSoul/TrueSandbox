--!strict

-- ============================================================
-- The main menu: rows of choices
-- ============================================================
-- The right column's choices, one to a row, the name on the left
-- and its control on the right:
--
--   WHO CAN PLAY
--   Players        [Just me] [Let others join]
--   Most players   [12 players       v]
--   Public list    [On] [Off]
--
-- A choice of two or three is a row of buttons, the picked one
-- marked (selected), so a controller reaches each with the d-pad. A
-- longer one is a dropdown; a number is a slider with its value.
-- Every name and heading keeps Layout.TEXT_EDGE from the edge.
-- ============================================================

local Layout = require("./layout")

local VALUE_WIDTH = 44

export type Buttons = {
    buttons: { UIButton },
    select: (index: number) -> (),
}

-- A caps heading over a group of rows.
local function heading(parent: UIParent, text: string): UILabel
    local row = UI.panel({ parent = parent, layout = "row", gap = 0, height = Layout.ROW + Layout.SMALL_GAP })
    UI.panel({ parent = row, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    return UI.label({ parent = row, text = text, role = "label", verticalAlign = "end", height = Layout.ROW + Layout.SMALL_GAP })
end

-- A row with its name; the control goes in after it. A name too
-- long for one line takes two, in a taller row, and past that is cut
-- short with "…". The row's help shows over its name and its control
-- alike, so hovering the button you're about to press explains it.
local NAME_LINES = 2
local helpOfRow: { [UIParent]: string } = setmetatable({}, { __mode = "k" }) :: any

local function helpFor(parent: UIParent): string?
    return helpOfRow[parent]
end

local function row(parent: UIParent, name: string, help: string?): UIPanel
    local sizes = UI.getTheme().sizes
    local room = Layout.LABEL_WIDTH - Layout.SMALL_GAP
    local isLong = UI.measure(name, { textSize = sizes.bodyText }) > room
    local height = if isLong then Layout.CONTROL + sizes.bodyText + Layout.SMALL_GAP else Layout.CONTROL
    local line = UI.panel({ parent = parent, layout = "row", gap = 0, height = height, tooltip = help })
    helpOfRow[line] = help
    UI.panel({ parent = line, box = "none", width = Layout.TEXT_EDGE, height = 1 })
    UI.label({
        parent = line,
        text = UI.fit(name, room, { textSize = sizes.bodyText, lines = if isLong then NAME_LINES else 1 }),
        verticalAlign = "center",
        tooltip = help,
        width = Layout.LABEL_WIDTH,
        height = height,
    })
    return line
end

-- Two or three buttons side by side; pressing one marks it.
local function buttons(parent: UIParent, names: { string }, picked: number, changed: (index: number) -> ()): Buttons
    local holder = UI.panel({ parent = parent, layout = "row", gap = 0 })
    local sizes = UI.getTheme().sizes
    local list: { UIButton } = {}
    -- Each button fits its name, unless together they'd pass the
    -- column's edge: then they share the room, names cut short.
    local room = Layout.CONTROL_WIDTH - Layout.TEXT_EDGE
    local wanted = {}
    local total = 0
    for index, name in names do
        wanted[index] = UI.measure(name, { textSize = sizes.bodyText }) + 2 * Layout.TEXT_EDGE
        total += wanted[index]
    end
    for index, name in names do
        local width = if total <= room then wanted[index] else math.floor(room / #names)
        local button = UI.button({
            parent = holder,
            text = UI.fit(name, width - 2 * Layout.SMALL_GAP, { textSize = sizes.bodyText }),
            align = "center",
            selected = index == picked,
            tooltip = helpFor(parent),
            width = width,
            height = Layout.CONTROL,
        })
        button.pressed:connect(function()
            for at, other in list do
                other.selected = at == index
            end
            changed(index)
        end)
        table.insert(list, button)
    end
    return {
        buttons = list,
        select = function(index)
            for at, button in list do
                button.selected = at == index
            end
        end,
    }
end

local function dropdown(parent: UIParent, options: { string }, picked: number, changed: (index: number) -> ()): UIDropdown
    local box = UI.dropdown({
        parent = parent,
        options = options,
        selected = picked,
        tooltip = helpFor(parent),
        width = Layout.CONTROL_WIDTH - Layout.TEXT_EDGE,
    })
    box.changed:connect(changed)
    return box
end

local function shownNumber(value: number): string
    if value == math.floor(value) then
        return tostring(value)
    end
    return (string.gsub(string.format("%.2f", value), "0+$", ""))
end

local function slider(
    parent: UIParent,
    value: number,
    range: { min: number, max: number, step: number },
    changed: (value: number) -> ()
): UISlider
    local bar = UI.slider({
        parent = parent,
        value = value,
        min = range.min,
        max = range.max,
        step = range.step,
        tooltip = helpFor(parent),
        width = Layout.CONTROL_WIDTH - Layout.TEXT_EDGE - VALUE_WIDTH,
    })
    local shown = UI.label({
        parent = parent,
        text = shownNumber(value),
        role = "number",
        align = "end",
        verticalAlign = "center",
        width = VALUE_WIDTH,
        height = Layout.CONTROL,
    })
    bar.changed:connect(function(number)
        shown.text = shownNumber(number)
        changed(number)
    end)
    return bar
end

local function textField(parent: UIParent, options: { placeholder: string, secret: boolean?, text: string? }): UITextField
    return UI.textField({
        parent = parent,
        placeholder = options.placeholder,
        secret = options.secret,
        text = options.text,
        tooltip = helpFor(parent),
        width = Layout.CONTROL_WIDTH - Layout.TEXT_EDGE,
    })
end

return table.freeze({
    heading = heading,
    row = row,
    buttons = buttons,
    dropdown = dropdown,
    slider = slider,
    textField = textField,
    shownNumber = shownNumber,
})
