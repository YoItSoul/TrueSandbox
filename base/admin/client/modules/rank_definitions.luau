--!strict

-- ============================================================
-- Admin: the Ranks page's editor
-- ============================================================
-- What each rank is, highest first, for people whose rank has the
-- ranks power:
--
--   [helper       ]  Make rank                 Undo: made the rank Helper
--   Admin (admin) · level 50 · built in · 2 people
--   kick, warn, ban, unban, mute, ...          Edit  Up  Down  Remove
--
-- Edit opens the rank's title, level, longest ban, and a box for
-- each power. Only the powers your own rank has can be ticked, and
-- the server checks everything again: a rank can never end up
-- stronger than yours, and superadmin can't be changed at all.
-- Ranks set in admin.toml say so and can only be changed there.
-- ============================================================

local Shared = require("../../shared/admin")

local BUTTON_WIDTH = 150
local FIELD_WIDTH = 260
local NAME_WIDTH = 420
local POWER_COLUMNS = 4
-- Each power in words. Pointing at one shows its name in admin.toml.
local POWER_LABELS: { [string]: string } = {
    kick = Translations.text("Kick"),
    warn = Translations.text("Warn"),
    ban = Translations.text("Ban"),
    unban = Translations.text("Unban"),
    mute = Translations.text("Mute"),
    spectate = Translations.text("Watch players"),
    teleport = Translations.text("Teleport"),
    freeze = Translations.text("Freeze"),
    cleanup = Translations.text("Clean up"),
    map = Translations.text("Change the map"),
    announce = Translations.text("Announce"),
    ranks = Translations.text("Give ranks"),
    see_log = Translations.text("See the log"),
}

export type Definition = {
    name: string,
    title: string,
    level: number,
    powers: { [string]: boolean },
    banHours: number,
    source: string,
    canChange: boolean,
    whyNot: string,
    holders: number,
}

export type Facts = {
    definitions: { Definition },
    givable: { [string]: boolean },
    highest: number,
    undo: string,
}

export type Edit = (action: string, rank: string, title: string, level: number, powers: { string }, banHours: number) -> ()

export type View = { show: (facts: Facts) -> () }

local function powersText(definition: Definition): string
    local names: { string } = {}
    for _, power in Shared.POWERS do
        if definition.powers[power] then
            table.insert(names, power)
        end
    end
    local bans = if definition.powers.ban and definition.banHours > 0 then " · " .. Translations.text("rank.ban_hours", { count = definition.banHours }) else ""
    return if #names > 0 then table.concat(names, ", ") .. bans else Translations.text("No powers yet")
end

local function holdersText(count: number): string
    return Translations.text("rank.holders", { count = count })
end

local function build(parent: UIPanel, width: number, height: number, edit: Edit): View
    local sizes = UI.getTheme().sizes
    local inside = width - 2 * (sizes.focusRing + sizes.focusGap) - sizes.gapMedium
    local textWidth = inside - 4 * BUTTON_WIDTH - 6 * sizes.gapLarge

    local top = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall })
    local newName = UI.textField({ parent = top, placeholder = Translations.text("A new rank's name, like helper"), width = NAME_WIDTH })
    local make = UI.button({ parent = top, text = Translations.text("Make rank"), width = BUTTON_WIDTH * 2 })
    local undoWidth = inside - NAME_WIDTH - BUTTON_WIDTH * 2 - 2 * sizes.gapSmall
    local undo = UI.button({ parent = top, text = Translations.text("Undo"), width = undoWidth })
    local list = UI.scroll({ parent = parent, width = width, height = height - sizes.control - sizes.gapMedium, gap = sizes.gapSmall })

    local editor = UI.panel({ parent = parent, box = "card", gap = sizes.gapSmall, width = inside, visible = false })
    local heading = UI.label({ parent = editor, text = "", role = "heading" })
    local fields = UI.panel({ parent = editor, layout = "grid", columns = 3, gap = sizes.gapSmall })
    for _, caption in { Translations.text("Title"), Translations.text("Level"), Translations.text("Longest ban, in hours (0 for any length)") } do
        UI.label({ parent = fields, text = caption, role = "caption", width = FIELD_WIDTH })
    end
    local titleField = UI.textField({ parent = fields, width = FIELD_WIDTH })
    local levelField = UI.textField({ parent = fields, width = FIELD_WIDTH })
    local banField = UI.textField({ parent = fields, width = FIELD_WIDTH })
    local levelHint = UI.label({ parent = editor, text = "", role = "small", width = inside - 2 * sizes.gapLarge })
    UI.label({ parent = editor, text = Translations.text("Powers"), role = "caption" })
    local grid = UI.panel({ parent = editor, layout = "grid", columns = POWER_COLUMNS, gap = sizes.gapSmall })
    local boxes: { [string]: UICheckbox } = {}
    for _, power in Shared.POWERS do
        local box =
            UI.checkbox({ parent = grid, text = POWER_LABELS[power] or power, width = FIELD_WIDTH })
        box.tooltip = Translations.text("{power} in admin.toml", { power = power })
        boxes[power] = box
    end
    local buttons = UI.panel({ parent = editor, layout = "row", gap = sizes.gapSmall })
    local save = UI.button({ parent = buttons, text = Translations.text("Save"), style = "primary", width = BUTTON_WIDTH })
    local cancel = UI.button({ parent = buttons, text = Translations.text("Cancel"), width = BUTTON_WIDTH })

    local editing: Definition? = nil

    local function close()
        editing = nil
        editor.visible = false
        list.visible = true
    end

    local function open(definition: Definition, facts: Facts)
        editing = definition
        heading.text = Translations.text("Editing {title} ({name})", { title = Players.shownText(definition.title), name = definition.name })
        titleField.text = definition.title
        levelField.text = tostring(definition.level)
        banField.text = tostring(definition.banHours)
        levelHint.text = Translations.text("Levels go from 1 to {highest}, below yours. Someone can only act on people with a lower level.", { highest = facts.highest })
        for power, box in boxes do
            box.checked = definition.powers[power] == true
            box.enabled = facts.givable[power] == true
        end
        list.visible = false
        editor.visible = true
        titleField:focus()
    end

    save.pressed:connect(function()
        local definition = editing
        if not definition then
            return
        end
        local powers: { string } = {}
        for _, power in Shared.POWERS do
            if boxes[power].checked then
                table.insert(powers, power)
            end
        end
        edit("save", definition.name, titleField.text, tonumber(levelField.text) or -1, powers, tonumber(banField.text) or 0)
        close()
    end)
    cancel.pressed:connect(close)
    make.pressed:connect(function()
        edit("make", string.lower(newName.text), "", 0, {}, 0)
        newName.text = ""
    end)
    undo.pressed:connect(function()
        edit("undo", "", "", 0, {}, 0)
    end)

    local function addButton(row: UIPanel, text: string, onPress: () -> ())
        local button = UI.button({ parent = row, text = text, width = BUTTON_WIDTH })
        button.pressed:connect(onPress)
    end

    local function addCard(definition: Definition, facts: Facts)
        local card = UI.panel({ parent = list, box = "card", layout = "row", gap = sizes.gapLarge, width = inside })
        local words = UI.panel({ parent = card, gap = 2, width = textWidth })
        local about = Translations.text("{title} ({name}) · level {level} · {source} · {holders}", {
            title = Players.shownText(definition.title),
            name = definition.name,
            level = definition.level,
            source = definition.source,
            holders = holdersText(definition.holders),
        })
        UI.label({ parent = words, text = about, width = textWidth })
        UI.label({ parent = words, text = powersText(definition), role = "small", width = textWidth })
        if not definition.canChange then
            UI.label({ parent = words, text = definition.whyNot, role = "caption", width = textWidth })
            return
        end
        local row = UI.panel({ parent = card, layout = "row", gap = sizes.gapSmall })
        addButton(row, Translations.text("Edit"), function()
            open(definition, facts)
        end)
        for _, move in { { id = "up", label = Translations.text("Up") }, { id = "down", label = Translations.text("Down") } } do
            addButton(row, move.label, function()
                edit(move.id, definition.name, "", 0, {}, 0)
            end)
        end
        addButton(row, Translations.text("Remove"), function()
            edit("remove", definition.name, "", 0, {}, 0)
        end)
    end

    local function show(facts: Facts)
        list:destroyChildren()
        close()
        local canMake = facts.givable.ranks == true and facts.highest >= 1
        newName.enabled = canMake
        make.enabled = canMake
        undo.enabled = facts.undo ~= ""
        undo.text = if facts.undo ~= "" then UI.fit(Translations.text("Undo: {what}", { what = Players.shownText(facts.undo) }), undoWidth - 2 * sizes.gapLarge) else Translations.text("Undo")
        for _, definition in facts.definitions do
            addCard(definition, facts)
        end
    end

    return { show = show }
end

return table.freeze({ build = build })
