--!strict

-- ============================================================
-- The spawn menu: a tool's settings
-- ============================================================
-- The picked tool's settings sit beside the tool list, one row each:
-- the setting's name, its control, and its value.
--
--   number   a slider, and the number (or its word, like
--            Strength's "Unbreakable") at the end
--   switch   an on and off switch
--   choice   a dropdown
--   key      a box: click it, then press a key
--
-- Rest the pointer on a setting to see what it does. Changing one
-- sends "tools:set" to the tool gun, which answers with the new
-- list. Each setting gives back a function that shows a new value,
-- so a change doesn't rebuild the card (which would drop a slider
-- you're dragging).
-- ============================================================

local Layout = require("./layout")
local ToolList = require("./tool_list")

type Setting = ToolList.Setting
type Tool = ToolList.Tool
type Update = (setting: Setting) -> ()
export type Updates = { [string]: Update }

local NAME_WIDTH = 110
local VALUE_WIDTH = 64

-- Widths follow the screen (layout.luau), so they're read each time
-- the settings are made.
local function settingsWidth(): number
    return Layout.SETTINGS_INSIDE
end

local function choiceWidth(): number
    return settingsWidth() - NAME_WIDTH - Layout.SMALL_GAP
end

local function sliderWidth(): number
    return choiceWidth() - VALUE_WIDTH - Layout.SMALL_GAP
end
local SAME_NUMBER = 1e-6
local WAITING_TEXT = "Press a key..."

-- The key setting waiting for you to press a key, if any.
local waitingKey: { tool: number, id: string }? = nil

local function set(tool: Tool, id: string, value: any)
    Messages.post("tools:set", { tool = tool.index, id = id, value = value })
end

local function shown(setting: Setting, value: any): string
    if type(value) ~= "number" then
        return ""
    end
    if setting.maxText and setting.max and value >= setting.max then
        return setting.maxText
    end
    local text = if math.floor(value) == value
        then tostring(value)
        else string.format("%.2f", value)
    return if setting.unit then `{text} {setting.unit}` else text
end

local function keyText(tool: Tool, setting: Setting): string
    local waiting = waitingKey
    local isWaiting = waiting ~= nil and waiting.tool == tool.index and waiting.id == setting.id
    local key = if type(setting.value) == "string" then setting.value else ""
    return if isWaiting then WAITING_TEXT elseif key == "" then "None" else key
end

-- A setting's name on the left, with its control to the right.
local function settingRow(parent: UIParent, setting: Setting): UIPanel
    local row = UI.panel({ parent = parent, layout = "row", gap = Layout.SMALL_GAP })
    UI.label({ parent = row, text = setting.label, width = NAME_WIDTH, tooltip = setting.help })
    return row
end

-- ============================================================
-- Each kind of setting
-- ============================================================

local function numberSetting(parent: UIParent, tool: Tool, setting: Setting): (Update, UIWidget)
    local row = settingRow(parent, setting)
    local slider = UI.slider({
        parent = row,
        min = setting.min,
        max = setting.max,
        step = setting.step,
        value = setting.value,
        width = sliderWidth(),
        tooltip = setting.help,
    })
    local value = UI.label({
        parent = row,
        text = shown(setting, setting.value),
        role = "small",
        align = "end",
        verticalAlign = "center",
        width = VALUE_WIDTH,
    })
    slider.changed:connect(function(picked)
        set(tool, setting.id, picked)
    end)
    return function(now)
        value.text = shown(now, now.value)
        if type(now.value) == "number" and math.abs(slider.value - now.value) > SAME_NUMBER then
            slider.value = now.value
        end
    end, slider
end

local function switchSetting(parent: UIParent, tool: Tool, setting: Setting): (Update, UIWidget)
    local box = UI.checkbox({
        parent = parent,
        text = setting.label,
        checked = setting.value == true,
        tooltip = setting.help,
    })
    box.changed:connect(function(isOn)
        set(tool, setting.id, isOn)
    end)
    return function(now)
        box.checked = now.value == true
    end, box
end

local function choiceSetting(parent: UIParent, tool: Tool, setting: Setting): (Update, UIWidget)
    local row = settingRow(parent, setting)
    local options = setting.options or {}
    local picked = if type(setting.value) == "number"
        then math.clamp(setting.value, 1, math.max(1, #options))
        else 1
    local dropdown = UI.dropdown({
        parent = row,
        options = options,
        selected = picked,
        width = choiceWidth(),
    })
    dropdown.changed:connect(function(index)
        set(tool, setting.id, index)
    end)
    return function(now)
        if type(now.value) == "number" then
            dropdown.selected = now.value
        end
    end, dropdown
end

local function keySetting(parent: UIParent, tool: Tool, setting: Setting): (Update, UIWidget)
    local row = settingRow(parent, setting)
    local button = UI.button({
        parent = row,
        width = choiceWidth(),
        text = keyText(tool, setting),
    })
    button.pressed:connect(function()
        waitingKey = { tool = tool.index, id = setting.id }
        button.text = WAITING_TEXT
    end)
    return function(now)
        button.text = keyText(tool, now)
    end, button
end

local SETTINGS: { [string]: (UIParent, Tool, Setting) -> (Update, UIWidget) } = {
    number = numberSetting,
    switch = switchSetting,
    choice = choiceSetting,
    key = keySetting,
}

-- ============================================================
-- The card
-- ============================================================

-- Gives back each setting's update, and the card's first control,
-- where Right from the tool list comes in. Down from the last control
-- goes round to the first, as a list does, instead of staying put (on
-- a slider, Left and Right move its value).
local function build(parent: UIParent, tool: Tool): (Updates, UIWidget?)
    local card = UI.panel({
        parent = parent,
        gap = Layout.SMALL_GAP,
        width = settingsWidth(),
    })
    local updates: Updates = {}
    local first: UIWidget? = nil
    local last: UIWidget? = nil
    for _, setting in tool.settings do
        local make = SETTINGS[setting.kind]
        if make then
            local update, control = make(card, tool, setting)
            updates[setting.id] = update
            first = first or control
            last = control
        end
    end
    if first and last and last ~= first then
        last:setFocusNext("down", first)
    end
    if tool.note then
        UI.label({ parent = card, text = tool.note, role = "small", width = settingsWidth() })
    end
    return updates, first
end

-- The key setting that's waiting takes this key. Escape keeps the
-- old key and Backspace clears it.
local function takeKey(key: string)
    local waiting = waitingKey
    if not waiting then
        return
    end
    waitingKey = nil
    if key ~= "Escape" then
        local value = if key == "Backspace" then "" else key
        Messages.post("tools:set", { tool = waiting.tool, id = waiting.id, value = value })
    end
end

local function stopWaiting()
    waitingKey = nil
end

local function isWaitingForKey(): boolean
    return waitingKey ~= nil
end

return table.freeze({
    build = build,
    takeKey = takeKey,
    stopWaiting = stopWaiting,
    isWaitingForKey = isWaitingForKey,
})
