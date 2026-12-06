--!strict

local Memory = require("./memory")

local STYLES: { UIStyle } = { "sharp", "soft", "dark", "light", "glass" }
local STYLE_NAMES = { "Sharp", "Soft", "Dark", "Light", "Glass" }
local ACCENTS = {
    { name = "Amber", color = { r = 1, g = 0.765, b = 0.361, a = 1 } },
    { name = "Teal", color = { r = 0.18, g = 0.72, b = 0.62, a = 1 } },
    { name = "Blue", color = { r = 0.3, g = 0.55, b = 0.95, a = 1 } },
    { name = "Pink", color = { r = 0.92, g = 0.4, b = 0.62, a = 1 } },
    { name = "Green", color = { r = 0.4, g = 0.8, b = 0.35, a = 1 } },
}

local function apply()
    local options = Memory.current().options
    local accent = ACCENTS[options.accent] or ACCENTS[1]
    UI.setTheme({ style = options.style, accent = accent.color, scale = options.scale })
end

return table.freeze({ STYLES = STYLES, STYLE_NAMES = STYLE_NAMES, ACCENTS = ACCENTS, apply = apply })
