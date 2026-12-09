--!strict

-- ============================================================
-- The spawn menu: options
-- ============================================================
-- The look of every menu in the game (UI.setTheme), and how Q
-- opens this one. Mods' menus follow the same theme, so they
-- never end up dark text on a dark panel.
-- ============================================================

local Inset = require("./inset")
local Layout = require("./layout")
local Memory = require("./memory")
local Theme = require("./theme")

local STYLES, STYLE_NAMES, ACCENTS = Theme.STYLES, Theme.STYLE_NAMES, Theme.ACCENTS

local function change(update: (Memory.Options) -> ())
    update(Memory.current().options)
    Memory.save()
    Theme.apply()
    Layout.refresh()
end

local NAME_WIDTH = 180
local CONTROL_WIDTH = Layout.PAGE_ROW_WIDTH - 2 * Layout.GAP - NAME_WIDTH - Layout.SMALL_GAP

local function labelled(parent: UIParent, text: string, help: string): UIPanel
    local row = UI.panel({ parent = parent, layout = "row", gap = Layout.SMALL_GAP })
    UI.label({ parent = row, text = text, width = NAME_WIDTH, tooltip = help })
    return row
end

local function build(parent: UIParent): UIPanel
    local options = Memory.current().options
    local panel = UI.panel({ parent = parent, gap = Layout.GAP, visible = false })
    UI.label({ parent = Inset.column(panel, 0), text = "Options", role = "heading" })
    local card = UI.panel({
        parent = panel,
        box = "card",
        gap = Layout.SMALL_GAP,
        width = Layout.PAGE_ROW_WIDTH,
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
        parent = UI.panel({ parent = card, layout = "row", gap = 0 }),
        min = 0.8,
        max = 1.6,
        step = 0.1,
        value = options.scale,
        width = NAME_WIDTH + Layout.SMALL_GAP + CONTROL_WIDTH,
    })
    local holdRow = UI.panel({ parent = card, layout = "row", gap = 0 })
    local hold = UI.checkbox({
        parent = holdRow,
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
})
