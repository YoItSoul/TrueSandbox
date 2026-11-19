--!strict

-- ============================================================
-- The main menu: the side column
-- ============================================================
-- The darker column on the left (box = "side"), like the game's
-- own Settings window:
--
--   * the game's name and what it's about
--   * the pages: Play, Find a server, and Join a game. They're
--     quiet buttons (look = "quiet"), and the open one is the
--     highlight pill (selected = true).
--   * Settings, Voice and audio, Mods, and the map editor, which
--     open windows of their own. Mods is where you see what every
--     mod does, read its guide, and make a new mod of your own.
--   * your name, used for joining and for the title of a game you
--     host. The game remembers it (Session.playerName): until you
--     type one, it's a friendly random one like "Swift Otter 42".
-- ============================================================

local Layout = require("./layout")

local TAGLINE = "Build anything, break everything, and change the game itself."

export type Side = {
    pages: { UIButton },
    mapEditor: UIButton?,
    problem: UILabel,
    playerName: UITextField,
}

local function quietButton(parent: UIParent, text: string): UIButton
    return UI.button({ parent = parent, text = text, look = "quiet", width = Layout.SIDE_INSIDE })
end

local function windowButton(parent: UIParent, text: string, open: () -> ())
    quietButton(parent, text).pressed:connect(function()
        open()
    end)
end

local function buildNameField(side: UIPanel): UITextField
    local group = UI.panel({ parent = side, gap = Layout.SMALL_GAP })
    UI.label({ parent = group, text = "Your name", role = "caption" })
    return UI.textField({
        parent = group,
        placeholder = "Player",
        text = Session.playerName(),
        width = Layout.SIDE_INSIDE,
    })
end

local function build(parent: UIParent, pageNames: { string }): Side
    local side = UI.panel({
        parent = parent,
        box = "side",
        gap = Layout.BIG_GAP,
        width = Layout.SIDE_WIDTH,
        height = Layout.SIDE_HEIGHT,
    })
    local heading = UI.panel({ parent = side, gap = Layout.TINY_GAP })
    UI.label({ parent = heading, text = "True Sandbox", role = "title" })
    UI.label({ parent = heading, text = TAGLINE, role = "small", width = Layout.SIDE_INSIDE })

    local list = UI.panel({ parent = side, gap = Layout.TINY_GAP })
    local pages: { UIButton } = {}
    for index, name in pageNames do
        local page = quietButton(list, name)
        page.selected = index == 1
        table.insert(pages, page)
    end
    windowButton(list, "Settings", UI.openSettings)
    windowButton(list, "Voice and audio", UI.openVoiceSettings)
    windowButton(list, "Mods", function()
        UI.openMods()
    end)
    local mapEditor = if Session.hasMapEditor() then quietButton(list, "Map editor") else nil
    local problem = UI.label({
        parent = list,
        text = "",
        role = "small",
        color = UI.getTheme().colors.red,
        width = Layout.SIDE_INSIDE,
        visible = false,
    })
    return {
        pages = pages,
        mapEditor = mapEditor,
        problem = problem,
        playerName = buildNameField(side),
    }
end

return table.freeze({ build = build })
