--!strict

-- ============================================================
-- The spawn menu: options
-- ============================================================
-- The look of every menu in the game (UI.setTheme), and how Q
-- opens this one. Mods' menus follow the same theme, so they
-- never end up dark text on a dark panel.
-- ============================================================

local Layout = require("./layout")
local Memory = require("./memory")

local STYLES: { UIStyle } = { "soft", "dark", "light", "glass" }
local STYLE_NAMES = { "Soft", "Dark", "Light", "Glass" }
local ACCENTS = {
    { name = "Amber", color = { r = 1, g = 0.765, b = 0.361, a = 1 } },
    { name = "Teal", color = { r = 0.18, g = 0.72, b = 0.62, a = 1 } },
    { name = "Blue", color = { r = 0.3, g = 0.55, b = 0.95, a = 1 } },
    { name = "Pink", color = { r = 0.92, g = 0.4, b = 0.62, a = 1 } },
    { name = "Green", color = { r = 0.4, g = 0.8, b = 0.35, a = 1 } },
}

local function applyTheme()
    local options = Memory.current().options
    local accent = ACCENTS[options.accent] or ACCENTS[1]
    UI.setTheme({ style = options.style, accent = accent.color, scale = options.scale })
end

local function change(update: (Memory.Options) -> ())
    update(Memory.current().options)
    Memory.save()
    applyTheme()
end

local NAME_WIDTH = 180
local CONTROL_WIDTH = Layout.TOOLS_ROW_WIDTH - 2 * Layout.GAP - NAME_WIDTH - Layout.SMALL_GAP

local function labelled(parent: UIParent, text: string, help: string): UIPanel
    local row = UI.panel({ parent = parent, layout = "row", gap = Layout.SMALL_GAP })
    UI.label({ parent = row, text = text, width = NAME_WIDTH, tooltip = help })
    return row
end

local function build(parent: UIParent): UIPanel
    local options = Memory.current().options
    local panel = UI.panel({ parent = parent, gap = Layout.GAP, visible = false })
    UI.label({ parent = panel, text = "Options", role = "heading" })
    local card = UI.panel({
        parent = panel,
        box = "card",
        gap = Layout.SMALL_GAP,
        width = Layout.TOOLS_ROW_WIDTH,
    })

    local accentNames = {}
    for _, accent in ACCENTS do
        table.insert(accentNames, accent.name)
    end
    local style = UI.dropdown({
        parent = labelled(card, "Look", "How every menu in the game looks"),
        options = STYLE_NAMES,
        selected = table.find(STYLES, options.style) or 1,
        width = CONTROL_WIDTH,
    })
    local accent = UI.dropdown({
        parent = labelled(card, "Highlight", "The color picked things are marked with"),
        options = accentNames,
        selected = options.accent,
        width = CONTROL_WIDTH,
    })
    local sizeRow = labelled(card, "Text size", "Bigger text for big screens or far-away couches")
    local sizeLabel = UI.label({ parent = sizeRow, text = `{math.round(options.scale * 100)}%` })
    local size = UI.slider({
        parent = card,
        min = 0.8,
        max = 1.6,
        step = 0.1,
        value = options.scale,
        width = NAME_WIDTH + Layout.SMALL_GAP + CONTROL_WIDTH,
    })
    local hold = UI.checkbox({
        parent = card,
        text = "Hold the spawn menu's key to keep it open",
        checked = options.holdToOpen,
        tooltip = "Off: tap the key to open it, and tap it again to close it",
    })

    style.changed:connect(function(index)
        change(function(current)
            current.style = STYLES[index]
        end)
    end)
    accent.changed:connect(function(index)
        change(function(current)
            current.accent = index
        end)
    end)
    size.changed:connect(function(value)
        sizeLabel.text = `{math.round(value * 100)}%`
        change(function(current)
            current.scale = value
        end)
    end)
    hold.changed:connect(function(isOn)
        change(function(current)
            current.holdToOpen = isOn
        end)
    end)
    return panel
end

return table.freeze({
    build = build,
    applyTheme = applyTheme,
})
