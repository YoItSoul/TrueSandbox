--!strict

-- ============================================================
-- The tool gun: drawing a tool's settings
-- ============================================================
-- Each tool gets a raised card (box = "card") in the tool menu:
-- its name, what it does, then its settings from setting_lists.luau,
-- each drawn its own way:
--
--   number   its name and a box you can type into, then a slider
--   switch   an on and off switch
--   choice   its name and a dropdown
--   key      its name and a button: click it, then press a key
--
-- Above them, a tool with settings has its presets
-- (presets_view.luau). Resting the pointer on a setting shows what it
-- does. Every change
-- goes through tool_values.luau, which checks it and tells the
-- server. A tool with no settings says so.
-- ============================================================

local Shared = require("../../shared/tools")
local KeyPicker = require("./key_picker")
local KeyWords = require("./key_words")
local Lists = require("./setting_lists")
local PresetsView = require("./presets_view")
local ShareView = require("./share_view")
local Values = require("./tool_values")

export type View = { panel: UIPanel, refresh: () -> () }

-- How wide the card's inside is, and its setting names, so every
-- row lines up. A flat card (in the spawn menu's tools column) has no
-- box of its own and the menu's big name, so it sits in the column
-- like the menu's own parts.
export type Look = { width: number, nameWidth: number, isFlat: boolean? }

-- Where a row goes: the card, the tool's name, and its look. `first`
-- and `last` are the first and last things a controller can reach on
-- it, so Down from the last one can go round to the top.
type Card = { panel: UIPanel, tool: string, look: Look, first: UIWidget?, lastLine: { UIWidget } }

type Row = (card: Card, setting: Lists.Setting) -> () -> ()

local sizes = UI.getTheme().sizes
local NUMBER_WIDTH = 160

local function controlWidth(look: Look): number
    return look.width - look.nameWidth - sizes.gapSmall
end

local function shown(setting: Lists.Setting, value: any): string
    if setting.maxText and setting.max and value >= setting.max then
        return setting.maxText
    end
    local isWhole = math.floor(value) == value
    local text = if isWhole then tostring(value) else string.format("%.2f", value)
    return if setting.unit then `{text} {setting.unit}` else text
end

-- A setting's name on the left, with its control to the right.
local function namedRow(card: Card, setting: Lists.Setting): UIPanel
    local row = UI.panel({ parent = card.panel, layout = "row", gap = sizes.gapSmall })
    UI.label({
        parent = row,
        text = setting.label,
        width = card.look.nameWidth,
        verticalAlign = "center",
        tooltip = setting.help,
    })
    return row
end

-- Each row calls this for its controls, a line at a time, top to
-- bottom: a line can hold more than one, like Share's two buttons.
local function reachLine(card: Card, line: { UIWidget })
    if #line > 0 then
        card.first = card.first or line[1]
        card.lastLine = line
    end
end

local function reach(card: Card, widget: UIWidget?)
    if widget then
        reachLine(card, { widget })
    end
end

-- ============================================================
-- Each kind of setting
-- ============================================================

local function numberRow(card: Card, setting: Lists.Setting): () -> ()
    local tool = card.tool
    local typed = UI.textField({
        parent = namedRow(card, setting),
        width = NUMBER_WIDTH,
        tooltip = "Type a number and press Enter",
    })
    local slider = UI.slider({
        parent = card.panel,
        min = setting.min,
        max = setting.max,
        step = setting.step,
        width = card.look.width,
        tooltip = setting.help,
    })
    reach(card, typed)
    reach(card, slider)
    slider.changed:connect(function(value)
        Values.set(tool, setting.id, value)
    end)
    typed.submitted:connect(function(text)
        local number = tonumber((string.match(text, "^%s*([%-%d%.]+)")))
        local isTopWord = setting.maxText ~= nil and string.lower(text) == string.lower(setting.maxText)
        if isTopWord then
            number = setting.max
        end
        if number then
            Values.set(tool, setting.id, number)
        end
    end)
    local lastShown: number? = nil
    return function()
        local value = Values.get(tool, setting.id)
        if value ~= lastShown then
            lastShown = value
            slider.value = value
            typed.text = shown(setting, value)
        end
    end
end

local function switchRow(card: Card, setting: Lists.Setting): () -> ()
    local tool = card.tool
    local box = UI.checkbox({ parent = card.panel, text = setting.label, tooltip = setting.help })
    reach(card, box)
    box.changed:connect(function(isOn)
        Values.set(tool, setting.id, isOn)
    end)
    return function()
        box.checked = Values.get(tool, setting.id) == true
    end
end

local function choiceRow(card: Card, setting: Lists.Setting): () -> ()
    local tool = card.tool
    local dropdown = UI.dropdown({
        parent = namedRow(card, setting),
        options = setting.options or {},
        width = controlWidth(card.look),
    })
    reach(card, dropdown)
    dropdown.changed:connect(function(index)
        Values.set(tool, setting.id, index)
    end)
    return function()
        dropdown.selected = Values.get(tool, setting.id)
    end
end

local function keyRow(card: Card, setting: Lists.Setting): () -> ()
    local tool = card.tool
    local picker = KeyPicker.make({
        parent = namedRow(card, setting),
        width = controlWidth(card.look),
        getKey = function()
            return Values.get(tool, setting.id) or ""
        end,
        setKey = function(key)
            Values.set(tool, setting.id, key)
        end,
    })
    reach(card, picker.button)
    return picker.refresh
end

-- A line of text, kept as it's typed. A value cut to its letters shows
-- cut, so the field never says more than the tool will use.
local function textRow(card: Card, setting: Lists.Setting): () -> ()
    local tool = card.tool
    local field = UI.textField({
        parent = namedRow(card, setting),
        width = controlWidth(card.look),
        tooltip = setting.help,
    })
    reach(card, field)
    field.changed:connect(function(text)
        Values.set(tool, setting.id, text)
    end)
    local lastShown: string? = nil
    return function()
        local value = Values.get(tool, setting.id) or ""
        if value ~= lastShown then
            lastShown = value
            field.text = value
        end
    end
end

-- A color, kept as "#rrggbb" (or "#rrggbbaa" with alpha), picked with
-- the game's color picker under the setting's name.
local function hexOf(color: Color, withAlpha: boolean): string
    local function byte(part: number): string
        return string.format("%02x", math.clamp(math.round(part * 255), 0, 255))
    end
    local hex = `#{byte(color.r)}{byte(color.g)}{byte(color.b)}`
    return if withAlpha then hex .. byte(color.a or 1) else hex
end

local function colorRow(card: Card, setting: Lists.Setting): () -> ()
    local tool = card.tool
    namedRow(card, setting)
    local withAlpha = setting.alpha == true
    local picker = UI.colorPicker({ parent = card.panel, alpha = withAlpha, tooltip = setting.help })
    reach(card, picker)
    picker.changed:connect(function(color)
        Values.set(tool, setting.id, hexOf(color, withAlpha))
    end)
    local lastShown: string? = nil
    return function()
        local value = Values.get(tool, setting.id) or "#ffffff"
        if value ~= lastShown then
            lastShown = value
            local ok, color = pcall(Color.fromHex, value)
            if ok then
                picker.color = color
            end
        end
    end
end

local ROWS: { [Lists.SettingKind]: Row } = {
    number = numberRow,
    switch = switchRow,
    choice = choiceRow,
    key = keyRow,
    text = textRow,
    color = colorRow,
}

-- ============================================================
-- The card
-- ============================================================

local function build(parent: UIParent, tool: Shared.Tool, look: Look): View
    local panel = UI.panel({
        parent = parent,
        box = if look.isFlat then "none" else "card",
        gap = sizes.gapSmall,
        width = if look.isFlat then look.width else nil,
        visible = false,
    })
    if look.isFlat then
        UI.label({ parent = panel, text = string.upper(Shared.titleOf(tool)), role = "title" })
    else
        UI.label({ parent = panel, text = Shared.titleOf(tool), role = "heading" })
    end
    local card: Card = { panel = panel, tool = tool.name, look = look, lastLine = {} }
    local list = Lists.listOf(tool.name)
    local refreshes: { () -> () } = {}
    if list then
        reach(card, PresetsView.build(panel, tool.name, look))
    end
    local shareField, shareButtons = ShareView.build(panel, tool.name, look)
    reach(card, shareField)
    reachLine(card, shareButtons or {})
    for _, setting in if list then list.settings else {} do
        table.insert(refreshes, ROWS[setting.kind](card, setting))
    end
    -- Down from the last setting goes round to the top, as a list
    -- does, instead of staying put on a card low in the menu (on a
    -- slider, Left and Right move its value).
    for _, last in card.lastLine do
        if card.first and last ~= card.first then
            last:setFocusNext("down", card.first)
        end
    end
    local note = if list then list.note else "This tool has no settings."
    if note then
        UI.label({ parent = panel, text = KeyWords.rich(note), rich = true, role = "small", width = look.width })
    end
    return {
        panel = panel,
        refresh = function()
            for _, refresh in refreshes do
                refresh()
            end
        end,
    }
end

return table.freeze({ build = build })
