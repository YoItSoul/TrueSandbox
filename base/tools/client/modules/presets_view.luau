--!strict

-- ============================================================
-- The tool gun: the presets row on a tool's card
-- ============================================================
-- At the top of each tool's settings in the tool menu (E):
--
--   Presets  [ Pick a preset   v ]   picking one loads it at once
--   [ Save as... ] [ Delete ]
--   [ name            ] [ Save ] [ Cancel ]   while saving
--
-- Delete and saving over a preset of the same name each ask for a
-- second press, so neither happens by accident. Base's presets and
-- Defaults can be loaded but not deleted or saved over. What
-- happened shows in a line under the row.
-- ============================================================

local Presets = require("./tool_presets")

export type Look = { width: number, nameWidth: number }

local sizes = UI.getTheme().sizes
local PICK = "Pick a preset"
local CONFIRM_SECONDS = 4

type Row = {
    tool: string,
    dropdown: UIDropdown,
    delete: UIButton,
    naming: UIPanel,
    field: UITextField,
    save: UIButton,
    said: UILabel,
    entries: { Presets.Entry },
    picked: Presets.Entry?,
    -- The name a second press would delete or replace, until when.
    armed: string?,
    armedUntil: number,
}

local function say(row: Row, text: string)
    row.said.text = text
    row.said.visible = text ~= ""
end

local function arm(row: Row, name: string)
    row.armed = name
    row.armedUntil = Timers.now() + CONFIRM_SECONDS
end

local function isArmed(row: Row, name: string): boolean
    return row.armed == name and Timers.now() < row.armedUntil
end

local function disarm(row: Row)
    row.armed = nil
    row.delete.text = "Delete"
    row.save.text = "Save"
end

local function shownName(entry: Presets.Entry): string
    return if entry.isLocked and entry.name ~= "Defaults" then `{entry.name} (Base)` else entry.name
end

-- Lists the presets again, after one is saved or deleted, and picks
-- the one named, if any.
local function relist(row: Row, picking: string?)
    row.entries = Presets.entries(row.tool)
    local options = { PICK }
    local selected = 1
    for index, entry in row.entries do
        table.insert(options, shownName(entry))
        if picking and string.lower(entry.name) == string.lower(picking) then
            selected = index + 1
        end
    end
    row.dropdown.options = options
    row.dropdown.selected = selected
    row.picked = if selected > 1 then row.entries[selected - 1] else nil
    row.delete.enabled = row.picked ~= nil and not (row.picked :: Presets.Entry).isLocked
end

local function picked(row: Row, index: number)
    disarm(row)
    local entry = row.entries[index - 1]
    row.picked = entry
    row.delete.enabled = entry ~= nil and not entry.isLocked
    if not entry then
        return
    end
    if Presets.load(row.tool, entry.name) then
        say(row, `Loaded {entry.name}.`)
    else
        say(row, `None of {entry.name}'s settings fit this tool now.`)
    end
end

local function deletePressed(row: Row)
    local entry = row.picked
    if not entry or entry.isLocked then
        return
    end
    if not isArmed(row, entry.name) then
        arm(row, entry.name)
        row.delete.text = "Delete it?"
        say(row, `Press Delete again to delete {entry.name}.`)
        return
    end
    disarm(row)
    local problem = Presets.delete(row.tool, entry.name)
    say(row, problem or `Deleted {entry.name}.`)
    relist(row, nil)
end

local function savePressed(row: Row)
    local typed = row.field.text
    if Presets.has(row.tool, typed) and not isArmed(row, string.lower(typed)) then
        arm(row, string.lower(typed))
        row.save.text = "Replace?"
        say(row, `You have a preset called {typed}. Press Save again to replace it.`)
        return
    end
    disarm(row)
    local name, problem = Presets.save(row.tool, typed)
    if not name then
        say(row, problem or "")
        return
    end
    row.naming.visible = false
    say(row, `Saved {name}.`)
    relist(row, name)
end

-- A name to start from: the preset you picked, if it's yours, or the
-- next free "Preset" number.
local function suggestedName(row: Row): string
    local entry = row.picked
    if entry and not entry.isLocked then
        return entry.name
    end
    local number = 1
    while Presets.has(row.tool, `Preset {number}`) do
        number += 1
    end
    return `Preset {number}`
end

local function startSaving(row: Row)
    disarm(row)
    row.naming.visible = true
    row.field.text = suggestedName(row)
    row.field:focus()
    say(row, "")
end

-- Gives back the presets dropdown, the first thing a controller reaches.
local function build(parent: UIPanel, tool: string, look: Look): UIWidget
    local top = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall })
    UI.label({
        parent = top,
        text = "Presets",
        width = look.nameWidth,
        verticalAlign = "center",
        tooltip = "Load a set of settings, or save the ones you have now.",
    })
    local controlWidth = look.width - look.nameWidth - sizes.gapSmall
    local dropdown = UI.dropdown({ parent = top, options = { PICK }, width = controlWidth })
    local buttons = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall })
    local half = (look.width - sizes.gapSmall) / 2
    local saveAs = UI.button({ parent = buttons, text = "Save as...", width = half, tooltip = "Save this tool's settings as they are now, under a name." })
    local delete = UI.button({ parent = buttons, text = "Delete", width = half, enabled = false })
    local naming = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall, visible = false })
    local buttonWidth = 90
    local field = UI.textField({
        parent = naming,
        width = look.width - 2 * (buttonWidth + sizes.gapSmall),
        placeholder = "A name for these settings",
    })
    local save = UI.button({ parent = naming, text = "Save", width = buttonWidth })
    local cancel = UI.button({ parent = naming, text = "Cancel", width = buttonWidth })
    local said = UI.label({ parent = parent, text = "", role = "small", width = look.width, visible = false })
    local row: Row = {
        tool = tool,
        dropdown = dropdown,
        delete = delete,
        naming = naming,
        field = field,
        save = save,
        said = said,
        entries = {},
        picked = nil,
        armed = nil,
        armedUntil = 0,
    }
    relist(row, nil)
    dropdown.changed:connect(function(index)
        picked(row, index)
    end)
    delete.pressed:connect(function()
        deletePressed(row)
    end)
    saveAs.pressed:connect(function()
        startSaving(row)
    end)
    save.pressed:connect(function()
        savePressed(row)
    end)
    field.submitted:connect(function()
        savePressed(row)
    end)
    cancel.pressed:connect(function()
        disarm(row)
        naming.visible = false
        say(row, "")
    end)
    return dropdown
end

return table.freeze({ build = build })
