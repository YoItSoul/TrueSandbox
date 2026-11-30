--!strict

-- ============================================================
-- The Weapon Lab: the window
-- ============================================================
-- A window in the top right corner in the game's soft look, out of
-- the way of the gun in your hands:
--
--   Weapon Lab, and the gun you hold
--   what to move: quiet buttons, the picked one is the highlight
--     pill (selected = true)
--   where it is now, and X- X+ Y- Y+ Z- Z+ to nudge it
--   how far each press moves it
--   the code to paste, and Copy as code (the one main button)
--   the keys, and Stop the Lab
--
-- This file only makes the widgets. What they do is up to
-- client/weapon_lab.luau.
-- ============================================================

local WINDOW_WIDTH = 560
local TARGET_COLUMNS = 2
local NUDGE_COLUMNS = 6
local KEY_HELP = "The arrow keys and Page Up and Page Down nudge it while the window is "
    .. "closed. weapon_lab in the console opens and closes the window."

local sizes = UI.getTheme().sizes
local INSIDE = WINDOW_WIDTH - 2 * sizes.gapHuge

export type Nudge = { button: UIButton, direction: vector }

export type Window = {
    window: UIPanel,
    weaponName: UILabel,
    targets: { UIButton },
    value: UILabel,
    nudges: { Nudge },
    step: UIDropdown,
    code: UITextField,
    copy: UIButton,
    keys: UILabel,
    stop: UIButton,
}

local AXES: { { name: string, direction: vector } } = {
    { name = "X", direction = vector.create(1, 0, 0) },
    { name = "Y", direction = vector.create(0, 1, 0) },
    { name = "Z", direction = vector.create(0, 0, 1) },
}

local function columnWidth(columns: number, gap: number): number
    return (INSIDE - (columns - 1) * gap) // columns
end

local function buildTargets(parent: UIParent, names: { string }): { UIButton }
    local grid = UI.panel({
        parent = parent,
        layout = "grid",
        columns = TARGET_COLUMNS,
        gap = sizes.gapTiny,
    })
    local width = columnWidth(TARGET_COLUMNS, sizes.gapTiny)
    local buttons: { UIButton } = {}
    for _, name in names do
        local button = UI.button({ parent = grid, text = name, style = "quiet", width = width })
        table.insert(buttons, button)
    end
    return buttons
end

-- X- X+ Y- Y+ Z- Z+, each nudging the picked point one way.
local function buildNudges(parent: UIParent): { Nudge }
    local grid = UI.panel({
        parent = parent,
        layout = "grid",
        columns = NUDGE_COLUMNS,
        gap = sizes.gapTiny,
    })
    local width = columnWidth(NUDGE_COLUMNS, sizes.gapTiny)
    local nudges: { Nudge } = {}
    for _, axis in AXES do
        for _, sign in { -1, 1 } do
            local text = `{axis.name}{if sign < 0 then "-" else "+"}`
            local button =
                UI.button({ parent = grid, text = text, align = "center", width = width })
            table.insert(nudges, { button = button, direction = axis.direction * sign })
        end
    end
    return nudges
end

local function buildStep(parent: UIParent, stepNames: { string }): UIDropdown
    local row = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall })
    local name = "Each press"
    UI.label({ parent = row, text = name, verticalAlign = "center" })
    return UI.dropdown({
        parent = row,
        options = stepNames,
        width = INSIDE - UI.measure(name) - sizes.gapSmall,
    })
end

local function build(targetNames: { string }, stepNames: { string }): Window
    local window = UI.panel({
        anchor = "top_right",
        offset = { x = -sizes.gapLarge, y = sizes.gapLarge },
        gap = sizes.gapMedium,
        width = WINDOW_WIDTH,
        visible = false,
    })
    local heading = UI.panel({ parent = window, gap = sizes.gapTiny })
    UI.label({ parent = heading, text = "Weapon Lab", role = "heading" })
    local weaponName = UI.label({ parent = heading, text = "", role = "small", width = INSIDE })
    UI.label({ parent = window, text = "What to move", role = "caption" })
    local targets = buildTargets(window, targetNames)
    local value = UI.label({ parent = window, text = "", width = INSIDE })
    local nudges = buildNudges(window)
    local step = buildStep(window, stepNames)
    local code = UI.textField({ parent = window, text = "", placeholder = "Press Copy as code" })
    local copy =
        UI.button({ parent = window, text = "Copy as code", style = "primary", align = "center" })
    local keys = UI.label({ parent = window, text = KEY_HELP, role = "small", width = INSIDE })
    local stop = UI.button({ parent = window, text = "Stop the Lab", align = "center" })
    return {
        window = window,
        weaponName = weaponName,
        targets = targets,
        value = value,
        nudges = nudges,
        step = step,
        code = code,
        copy = copy,
        keys = keys,
        stop = stop,
    }
end

return table.freeze({ build = build })
