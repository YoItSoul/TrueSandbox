--!strict

-- ============================================================
-- The main menu: the mode's settings
-- ============================================================
-- A game mode can list settings for the host to pick ([[setting]]
-- in its mod.toml), like Traitor's round length. They show under the
-- tiles, folded away to start with, as the mode asks them:
--
--   Traitor's settings
--   How many minutes is a round?        [=====o-----]  8
--   How many players are traitors?      [One in four    v]
--   [x] Warm up while waiting for players?
--
-- A number is a slider with its value beside it, a switch is a
-- checkbox, and a choice is a dropdown. What you pick is kept for
-- the mode (choices.luau) and goes to Session.start when you press
-- Play. A mode without settings shows nothing here.
-- ============================================================

local Choices = require("./choices")
local Layout = require("./layout")
local Library = require("./library")

local CONTROL_SHARE = 0.34
local VALUE_SHARE = 0.06
local SLIDER_STEPS = 100 -- for a number without a step

export type ModeSettings = {
    section: UISection,
    show: () -> (),
}

local function shownNumber(value: number): string
    if value == math.floor(value) then
        return tostring(value)
    end
    return (string.gsub(string.format("%.2f", value), "0+$", ""))
end

local function row(parent: UIParent, setting: ModeSetting): UIPanel
    local line = UI.panel({ parent = parent, layout = "row", gap = Layout.GAP, width = Layout.TILES_WIDTH })
    UI.label({ parent = line, text = setting.text, verticalAlign = "center", grow = true })
    return line
end

local function numberRow(parent: UIParent, setting: ModeSetting, value: number, picked: (ModeSettingValue) -> ())
    local line = row(parent, setting)
    local least, most = setting.min or 0, setting.max or 1
    local slider = UI.slider({
        parent = line,
        value = value,
        min = least,
        max = most,
        step = setting.step or (most - least) / SLIDER_STEPS,
        width = math.floor(Layout.TILES_WIDTH * CONTROL_SHARE),
    })
    local shown = UI.label({
        parent = line,
        text = shownNumber(value),
        verticalAlign = "center",
        width = math.floor(Layout.TILES_WIDTH * VALUE_SHARE),
    })
    slider.changed:connect(function(number)
        shown.text = shownNumber(number)
        picked(number)
    end)
end

local function choiceRow(parent: UIParent, setting: ModeSetting, value: string, picked: (ModeSettingValue) -> ())
    local choices = setting.choices or {}
    local dropdown = UI.dropdown({
        parent = row(parent, setting),
        options = choices,
        selected = table.find(choices, value) or 1,
        width = math.floor(Layout.TILES_WIDTH * (CONTROL_SHARE + VALUE_SHARE)),
    })
    dropdown.changed:connect(function(index)
        picked(choices[index])
    end)
end

local function switchRow(parent: UIParent, setting: ModeSetting, value: boolean, picked: (ModeSettingValue) -> ())
    local checkbox = UI.checkbox({ parent = parent, text = setting.text, checked = value })
    checkbox.changed:connect(picked)
end

local function addRow(parent: UIParent, choice: Choices.Choice, setting: ModeSetting)
    local value = Choices.settingValue(choice, setting)
    local function picked(new: ModeSettingValue)
        Choices.setSetting(choice, setting.name, new)
    end
    if setting.kind == "number" and type(value) == "number" then
        numberRow(parent, setting, value, picked)
    elseif setting.kind == "choice" and type(value) == "string" then
        choiceRow(parent, setting, value, picked)
    elseif type(value) == "boolean" then
        switchRow(parent, setting, value, picked)
    end
end

local function build(parent: UIParent, choice: Choices.Choice, library: Library.Library): ModeSettings
    local section = UI.section({ parent = parent, title = "", expanded = false, gap = Layout.SMALL_GAP })

    -- Builds the rows again for the mode picked now, so a mode picked,
    -- or a game played again, shows its own settings as they are.
    local function show()
        local settings = Choices.modeSettings(choice, library)
        local mode = if choice.gameMode then library.mode(choice.gameMode) else nil
        section.visible = mode ~= nil and #settings > 0
        section:destroyChildren()
        if not mode then
            return
        end
        section.title = `{library.modeName(mode)}'s settings`
        for _, setting in settings do
            addRow(section, choice, setting)
        end
    end
    show()

    return { section = section, show = show }
end

return table.freeze({ build = build })
