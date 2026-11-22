--!strict

-- ============================================================
-- The spawn menu: a tool's settings
-- ============================================================
-- The picked tool's settings sit on a raised card (box = "card")
-- right under it. Each kind of setting is drawn its own way:
--
--   number   its name, a box you can type into, Reset, a slider
--   switch   an on and off switch
--   choice   its name and a dropdown
--   key      its name and a box: click it, then press a key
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

local SETTINGS_WIDTH = Layout.TOOLS_ROW_WIDTH - 2 * Layout.GAP
local NAME_WIDTH = 200
local NUMBER_WIDTH = 120
local CHOICE_WIDTH = SETTINGS_WIDTH - NAME_WIDTH - Layout.SMALL_GAP
local SAME_NUMBER = 1e-6
local WAITING_TEXT = "Press a key..."

-- The key setting waiting for you to press a key, if any.
local waitingKey: { tool: number, id: string }? = nil

-- Whether the player wants tips and key help (the game's settings).
local function hintsOn(): boolean
    return Accessibility.current().hints
end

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

local function numberSetting(parent: UIParent, tool: Tool, setting: Setting): Update
    local row = settingRow(parent, setting)
    local typed = UI.textField({
        parent = row,
        text = shown(setting, setting.value),
        width = NUMBER_WIDTH,
        tooltip = "Type a number and press Enter",
    })
    local reset = UI.button({
        parent = row,
        text = "Reset",
        role = "small",
        tooltip = `Back to {shown(setting, setting.default)}`,
        enabled = setting.value ~= setting.default,
    })
    local slider = UI.slider({
        parent = parent,
        min = setting.min,
        max = setting.max,
        step = setting.step,
        value = setting.value,
        width = SETTINGS_WIDTH,
        tooltip = setting.help,
    })
    slider.changed:connect(function(value)
        set(tool, setting.id, value)
    end)
    typed.submitted:connect(function(text)
        local topWord = setting.maxText
        if topWord and setting.max and string.lower(text) == string.lower(topWord) then
            set(tool, setting.id, setting.max)
            return
        end
        local number = tonumber((string.match(text, "^%s*([%-%d%.]+)")))
        if number then
            set(tool, setting.id, number)
        end
    end)
    reset.pressed:connect(function()
        set(tool, setting.id, setting.default)
    end)
    return function(now)
        typed.text = shown(now, now.value)
        reset.enabled = now.value ~= now.default
        if type(now.value) == "number" and math.abs(slider.value - now.value) > SAME_NUMBER then
            slider.value = now.value
        end
    end
end

local function switchSetting(parent: UIParent, tool: Tool, setting: Setting): Update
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
    end
end

local function choiceSetting(parent: UIParent, tool: Tool, setting: Setting): Update
    local row = settingRow(parent, setting)
    local options = setting.options or {}
    local picked = if type(setting.value) == "number"
        then math.clamp(setting.value, 1, math.max(1, #options))
        else 1
    local dropdown = UI.dropdown({
        parent = row,
        options = options,
        selected = picked,
        width = CHOICE_WIDTH,
    })
    dropdown.changed:connect(function(index)
        set(tool, setting.id, index)
    end)
    return function(now)
        if type(now.value) == "number" then
            dropdown.selected = now.value
        end
    end
end

local function keySetting(parent: UIParent, tool: Tool, setting: Setting): Update
    local row = settingRow(parent, setting)
    local button = UI.button({
        parent = row,
        width = CHOICE_WIDTH,
        text = keyText(tool, setting),
        tooltip = if hintsOn()
            then "Click, then press a key. Backspace clears it, and Escape keeps the old one."
            else nil,
    })
    button.pressed:connect(function()
        waitingKey = { tool = tool.index, id = setting.id }
        button.text = WAITING_TEXT
    end)
    return function(now)
        button.text = keyText(tool, now)
    end
end

local SETTINGS: { [string]: (UIParent, Tool, Setting) -> Update } = {
    number = numberSetting,
    switch = switchSetting,
    choice = choiceSetting,
    key = keySetting,
}

-- ============================================================
-- The card
-- ============================================================

local function build(parent: UIParent, tool: Tool): Updates
    local card = UI.panel({
        parent = parent,
        box = "card",
        gap = Layout.SMALL_GAP,
        width = Layout.TOOLS_ROW_WIDTH,
    })
    if tool.hint ~= "" and hintsOn() then
        UI.label({ parent = card, text = tool.hint, role = "small", width = SETTINGS_WIDTH })
    end
    local updates: Updates = {}
    for _, setting in tool.settings do
        local make = SETTINGS[setting.kind]
        if make then
            updates[setting.id] = make(card, tool, setting)
        end
    end
    if tool.note then
        UI.label({ parent = card, text = tool.note, role = "small", width = SETTINGS_WIDTH })
    end
    return updates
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
