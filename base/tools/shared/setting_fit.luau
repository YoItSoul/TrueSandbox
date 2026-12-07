--!strict

-- ============================================================
-- The tool gun: checking a setting's value
-- ============================================================
-- Both sides check settings the same way: your game before it
-- keeps a change (client/modules/tool_values.luau), and the server
-- before it keeps what your game sent for a tool another mod
-- defined (server/tools.luau). Numbers stay in range and snap to
-- their step (counted from min, as Tools.use counts them), choices
-- stay in their list, switches are true or false, keys are short
-- words ("" for none), and text is one line, cut to its max letters
-- (60 when it gives none), and a color is "#rrggbb", or "#rrggbbaa"
-- when the setting takes alpha. A setting with no kind is a number.
-- ============================================================

export type FitSetting = {
    read kind: string?,
    read default: any,
    read min: number?,
    read max: number?,
    read step: number?,
    read options: { string }?,
    read alpha: boolean?,
}

local LONGEST_KEY = 32
local LONGEST_TEXT = 60

-- One line, without control characters, at most `most` letters
-- (counted as letters, not bytes). Nil for text that isn't UTF-8.
local function oneLine(text: string, most: number): string?
    if not utf8.len(text) then
        return nil
    end
    local plain = string.gsub(text, "%c", "")
    if (utf8.len(plain) or 0) <= most then
        return plain
    end
    local cut = utf8.offset(plain, most + 1) or (#plain + 1)
    return string.sub(plain, 1, cut - 1)
end

-- A value the setting can take, or nil if it can't take this one.
local function fitted(setting: FitSetting, value: any): any
    local kind = setting.kind or "number"
    if kind == "number" and type(value) == "number" and value == value then
        local step = setting.step or 0
        local from = setting.min or 0
        local snapped = if step > 0 then from + math.round((value - from) / step) * step else value
        snapped = math.clamp(snapped, setting.min or -math.huge, setting.max or math.huge)
        -- Snapping can leave 0.30000000000000004; keep it to the step's digits.
        return tonumber(string.format("%.4f", snapped))
    elseif kind == "switch" and type(value) == "boolean" then
        return value
    elseif kind == "choice" and type(value) == "number" and setting.options then
        local index = math.floor(value)
        return if index >= 1 and index <= #setting.options then index else nil
    elseif kind == "key" and type(value) == "string" and #value <= LONGEST_KEY then
        return value
    elseif kind == "text" and type(value) == "string" then
        return oneLine(value, setting.max or LONGEST_TEXT)
    elseif kind == "color" and type(value) == "string" then
        local isPlain = string.match(value, "^#%x%x%x%x%x%x$") ~= nil
        local isSeeThrough = setting.alpha == true and string.match(value, "^#%x%x%x%x%x%x%x%x$") ~= nil
        return if isPlain or isSeeThrough then string.lower(value) else nil
    end
    return nil
end

-- What a setting starts at: its default if that fits, or else the
-- plainest value of its kind (a number is pulled into its range).
local PLAINEST: { [string]: any } = { number = 0, switch = false, choice = 1, key = "", text = "", color = "#ffffff" }

local function defaultOf(setting: FitSetting): any
    local kept = fitted(setting, setting.default)
    if kept ~= nil then
        return kept
    end
    local plainest = PLAINEST[setting.kind or "number"]
    local fits = fitted(setting, plainest)
    return if fits ~= nil then fits else plainest
end

return table.freeze({ fitted = fitted, defaultOf = defaultOf })
