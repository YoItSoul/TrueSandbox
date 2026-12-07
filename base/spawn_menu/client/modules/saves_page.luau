--!strict

-- ============================================================
-- The spawn menu: the Saves tab
-- ============================================================
-- Your builds, kept on your own computer, in three columns like the
-- other tabs:
--
--   index   This map and Every map, then each map you've saved on
--   cards   one card a save: its picture, name, how many things,
--           and when you made it, newest first
--   side    the picked save: its name, what it holds, where and when
--           it was made, and the mods it needs; Load where it was,
--           Load at crosshair, and Delete; then a name box and
--           Save what's mine
--
-- Save what's mine asks the server to save everything you own in
-- the world (server/saves.luau). Loading sends the save back, and the
-- server puts it down as yours, through its spawn rules, like a
-- paste. Load where it was is only for saves made on this map. Delete
-- asks once more before a save is gone for good. The search box
-- finds saves by name while this tab is open.
--
-- On a controller the d-pad goes from the index to the cards and on
-- to the buttons, and back the same way.
-- ============================================================

local Inset = require("./inset")
local Layout = require("./layout")
local SavesStore = require("./saves_store")
local Shared = require("../../shared/saves")

local CARD_WIDTH = 180
local PICTURE_HEIGHT = 112
local CARD_TEXT = 46
local COUNT_WIDTH = 40
local MOST_MAP_ROWS = 40
local NAME_LETTERS = 40
local DELETE_AGAIN = "Press again to delete"

type View = { section: "map" | "all" | "other", map: string? }

export type SavesPage = {
    panel: UIPanel,
    show: () -> (),
    search: (text: string) -> (),
}

type IndexRow = { card: UICard, name: UILabel, count: UILabel, view: View }
type SaveCard = { card: UICard, picture: UIImage, letter: UILabel, name: UILabel, about: UILabel, save: SavesStore.Card? }

-- ============================================================
-- 1. Words
-- ============================================================

local function count(number: number, one: string, many: string): string
    return if number == 1 then `1 {one}` else `{number} {many}`
end

local function sameDay(first: any, second: any): boolean
    return first.year == second.year and first.month == second.month and first.day == second.day
end

-- "today 21:40", "yesterday", or "3 Dec".
local function whenText(made: number): string
    local now = os.time()
    local day: any = os.date("*t", made)
    if sameDay(day, os.date("*t", now)) then
        return `today {os.date("%H:%M", made)}`
    elseif sameDay(day, os.date("*t", now - 24 * 60 * 60)) then
        return "yesterday"
    end
    return `{day.day} {os.date("%b", made)}`
end

local function trimmed(text: string): string
    return (string.gsub(text, "^%s*(.-)%s*$", "%1"))
end

local function currentMap(): (string, string)
    local session = Session.current()
    if session then
        return session.map.id, session.map.name
    end
    return "", "No map"
end

-- ============================================================
-- 2. The page
-- ============================================================

local function build(parent: UIParent, say: (text: string) -> ()): SavesPage
    local cards: { SavesStore.Card } = {}
    local view: View = { section = "map" }
    local picked: SavesStore.Card? = nil
    local searchText = ""
    local isDeleteArmed = false

    local panel = UI.panel({ parent = parent, layout = "row", gap = Layout.LINE, height = Layout.BODY_HEIGHT, visible = false })
    local indexColumn = UI.scroll({ parent = panel, width = Layout.INDEX_WIDTH, height = Layout.BODY_HEIGHT, gap = Layout.SMALL_GAP })
    local gridColumn = UI.scroll({ parent = panel, width = Layout.GRID_WIDTH, height = Layout.BODY_HEIGHT, gap = Layout.SMALL_GAP })
    local side = UI.panel({ parent = panel, width = Layout.TOOLS_WIDTH, height = Layout.BODY_HEIGHT, gap = Layout.SMALL_GAP })

    local function cardColumns(): number
        local room = Layout.GRID_WIDTH - Layout.GAP
        return math.max(1, math.floor((room + Layout.LINE) / CARD_WIDTH))
    end

    -- The index: Saves, then Maps.
    local savesHolder = UI.panel({ parent = indexColumn, gap = 0 })
    Inset.heading(savesHolder, "Saves", Layout.INDEX_ROW_WIDTH)
    local mapsHolder = UI.panel({ parent = indexColumn, gap = 0 })
    Inset.heading(mapsHolder, "Maps", Layout.INDEX_ROW_WIDTH)
    local indexRows: { IndexRow } = {}
    local mapRows: { IndexRow } = {}
    local refresh: () -> ()

    local function newIndexRow(holder: UIPanel): IndexRow
        local card = UI.card({ parent = holder, layout = "row", gap = 0, style = "marked", width = Layout.INDEX_ROW_WIDTH, height = Layout.ROW })
        local row: IndexRow = {
            card = card,
            name = UI.label({ parent = card, text = "", verticalAlign = "center", width = Layout.INDEX_ROW_WIDTH - 2 * Layout.CARD_EDGE - COUNT_WIDTH, height = Layout.ROW }),
            count = UI.label({ parent = card, text = "", role = "number", align = "end", verticalAlign = "center", width = COUNT_WIDTH, height = Layout.ROW }),
            view = { section = "map" },
        }
        card.pressed:connect(function()
            view = row.view
            refresh()
        end)
        table.insert(indexRows, row)
        return row
    end

    local thisMapRow = newIndexRow(savesHolder)
    local everyMapRow = newIndexRow(savesHolder)
    thisMapRow.view = { section = "map" }
    everyMapRow.view = { section = "all" }

    -- The cards, in a grid; a label says when there are none.
    local grid = UI.panel({ parent = gridColumn, layout = "grid", columns = cardColumns(), gap = 0 })
    local nothingRow = Inset.column(gridColumn, 0)
    local nothing = UI.label({ parent = nothingRow, text = "", role = "body", width = Layout.GRID_WIDTH - 2 * Layout.TEXT_EDGE, visible = false })
    local saveCards: { SaveCard } = {}

    -- The side: the picked save, its buttons, then saving.
    local sideColumn = Inset.column(side, Layout.SMALL_GAP)
    local sideWidth = Layout.TOOLS_WIDTH - 2 * Layout.TEXT_EDGE
    local title = UI.label({ parent = sideColumn, text = "", role = "heading", width = sideWidth })
    local facts = UI.label({ parent = sideColumn, text = "", role = "body", width = sideWidth })
    local loadHere = UI.button({ parent = sideColumn, text = "Load where it was", style = "primary", width = sideWidth })
    local twoButtons = UI.panel({ parent = sideColumn, layout = "row", gap = Layout.SMALL_GAP })
    local halfWidth = (sideWidth - Layout.SMALL_GAP) / 2
    local loadAim = UI.button({ parent = twoButtons, text = "Load at crosshair", width = halfWidth })
    local delete = UI.button({ parent = twoButtons, text = "Delete", style = "quiet", width = halfWidth })
    UI.panel({ parent = sideColumn, box = "none", width = sideWidth, height = Layout.GAP })
    UI.label({ parent = sideColumn, text = "Save", role = "label", width = sideWidth })
    local nameField = UI.textField({ parent = sideColumn, placeholder = "name this build", width = sideWidth })
    local saveMine = UI.button({ parent = sideColumn, text = "Save what's mine", width = sideWidth })

    -- ============================================================
    -- 3. Showing the saves
    -- ============================================================

    local function isShown(save: SavesStore.Card, mapId: string): boolean
        local onView = view.section == "all"
            or (view.section == "map" and save.map == mapId)
            or (view.section == "other" and save.map == view.map)
        if not onView then
            return false
        end
        return searchText == "" or string.find(string.lower(save.name), string.lower(searchText), 1, true) ~= nil
    end

    local function newSaveCard(): SaveCard
        local card = UI.card({ parent = grid, style = "tile", gap = 0, width = CARD_WIDTH, height = PICTURE_HEIGHT + CARD_TEXT })
        local holder = UI.panel({ parent = card, width = CARD_WIDTH, height = PICTURE_HEIGHT })
        local picture = UI.image({ parent = holder, width = CARD_WIDTH, height = PICTURE_HEIGHT })
        local letter = UI.label({ parent = holder, text = "", role = "title", align = "center", verticalAlign = "center", width = CARD_WIDTH, height = PICTURE_HEIGHT, visible = false })
        local words = Inset.column(card, 0)
        local textWidth = CARD_WIDTH - 2 * Layout.TEXT_EDGE
        local saveCard: SaveCard = {
            card = card,
            picture = picture,
            letter = letter,
            name = UI.label({ parent = words, text = "", width = textWidth }),
            about = UI.label({ parent = words, text = "", role = "small", width = textWidth }),
            save = nil,
        }
        card.pressed:connect(function()
            if saveCard.save then
                picked = saveCard.save
                isDeleteArmed = false
                refresh()
            end
        end)
        table.insert(saveCards, saveCard)
        return saveCard
    end

    local function showCard(saveCard: SaveCard, save: SavesStore.Card)
        saveCard.save = save
        local hasModel = save.picture ~= "" and Models.get(save.picture) ~= nil
        saveCard.picture.visible = hasModel
        if hasModel then
            saveCard.picture.model = save.picture
        end
        saveCard.letter.visible = not hasModel
        saveCard.letter.text = string.upper(string.sub(save.name, 1, 1))
        local textWidth = CARD_WIDTH - 2 * Layout.TEXT_EDGE
        saveCard.name.text = UI.fit(save.name, textWidth, { textSize = UI.getTheme().sizes.bodyText })
        saveCard.about.text = `{count(save.things, "thing", "things")}  ·  {whenText(save.made)}`
        saveCard.card.selected = picked ~= nil and picked.id == save.id
        saveCard.card.visible = true
    end

    local function showIndex(mapId: string)
        local onThisMap, byMap, names = 0, {} :: { [string]: number }, {} :: { [string]: string }
        local maps: { string } = {}
        for _, save in cards do
            if save.map == mapId then
                onThisMap += 1
            end
            if not byMap[save.map] then
                byMap[save.map] = 0
                names[save.map] = save.mapName
                table.insert(maps, save.map)
            end
            byMap[save.map] += 1
        end
        table.sort(maps, function(a, b)
            return names[a] < names[b]
        end)
        thisMapRow.name.text = "This map"
        thisMapRow.count.text = tostring(onThisMap)
        thisMapRow.card.selected = view.section == "map"
        everyMapRow.name.text = "Every map"
        everyMapRow.count.text = tostring(#cards)
        everyMapRow.card.selected = view.section == "all"
        local shownMaps = math.min(#maps, MOST_MAP_ROWS)
        for place = 1, shownMaps do
            local row = mapRows[place]
            if not row then
                row = newIndexRow(mapsHolder)
                table.insert(mapRows, row)
            end
            local map = maps[place]
            row.view = { section = "other", map = map }
            row.name.text = UI.fit(names[map], row.name.width, { textSize = UI.getTheme().sizes.bodyText })
            row.count.text = tostring(byMap[map])
            row.card.selected = view.section == "other" and view.map == map
            row.card.visible = true
        end
        for place = shownMaps + 1, #mapRows do
            mapRows[place].card.visible = false
        end
    end

    local function showSide(mapId: string)
        local save = picked
        loadHere.visible = save ~= nil
        twoButtons.visible = save ~= nil
        if not save then
            title.text = "No save picked"
            facts.text = "Pick a save to load it, or name what you've built and save it."
            return
        end
        title.text = UI.fit(save.name, sideWidth, { textSize = UI.getTheme().sizes.headingText })
        local lines = {
            `{count(save.things, "thing", "things")}, {count(save.joints, "joint", "joints")}`,
            `{save.mapName}, made {whenText(save.made)}`,
        }
        if #save.needs > 0 then
            table.insert(lines, `Needs: {table.concat(save.needs, ", ")}`)
        end
        facts.text = table.concat(lines, "\n")
        loadHere.enabled = save.map == mapId
        delete.text = if isDeleteArmed then DELETE_AGAIN else "Delete"
    end

    -- Right from the end of each row of cards goes to the side's first
    -- button; Left from the side goes back to the picked card.
    local function linkFocus(shown: { SaveCard }, columns: number)
        local sideFirst: UIWidget = if picked and loadHere.enabled then loadHere else if picked then loadAim else nameField
        local pickedCard: UIWidget? = nil
        for place, saveCard in shown do
            if place % columns == 0 or place == #shown then
                saveCard.card:setFocusNext("right", sideFirst)
            end
            if picked and saveCard.save and saveCard.save.id == picked.id then
                pickedCard = saveCard.card
            end
        end
        local back: UIWidget = pickedCard or (if shown[1] then shown[1].card else thisMapRow.card)
        for _, widget in { loadHere, loadAim, nameField, saveMine } :: { UIWidget } do
            widget:setFocusNext("left", back)
        end
        loadAim:setFocusNext("right", delete)
        delete:setFocusNext("left", loadAim)
        local first: UIWidget = if shown[1] then shown[1].card else sideFirst
        for _, row in indexRows do
            row.card:setFocusNext("right", first)
        end
    end

    refresh = function()
        local mapId = currentMap()
        if picked then
            local stillThere = false
            for _, save in cards do
                stillThere = stillThere or save.id == (picked :: SavesStore.Card).id
            end
            picked = if stillThere then picked else nil
        end
        showIndex(mapId)
        local columns = cardColumns()
        grid.columns = columns
        local shown: { SaveCard } = {}
        for _, save in cards do
            if isShown(save, mapId) then
                local saveCard = saveCards[#shown + 1] or newSaveCard()
                showCard(saveCard, save)
                table.insert(shown, saveCard)
            end
        end
        for place = #shown + 1, #saveCards do
            saveCards[place].card.visible = false
            saveCards[place].save = nil
        end
        nothing.visible = #shown == 0
        nothing.text = if searchText ~= "" then "No save has that name."
            elseif view.section == "map" then "Nothing saved on this map yet."
            else "Nothing saved yet."
        showSide(mapId)
        linkFocus(shown, columns)
    end

    -- ============================================================
    -- 4. Saving
    -- ============================================================
    -- Each save or load is numbered, so an answer to an older one is
    -- never taken for the newest.

    local nextAsk = 0
    type Saving = { ask: number, name: string, made: Shared.SaveMade?, pieces: { [number]: string }, count: number }
    local saving: Saving? = nil

    local function keep(state: Saving, made: Shared.SaveMade)
        local pieces = {}
        for part = 1, made.parts do
            table.insert(pieces, state.pieces[part])
        end
        local mapId, mapName = currentMap()
        local card, problem = SavesStore.put({
            id = "",
            name = state.name,
            map = mapId,
            mapName = mapName,
            made = os.time(),
            things = made.things,
            joints = made.joints,
            needs = made.needs,
            picture = made.picture,
        }, table.concat(pieces))
        saving = nil
        if not card then
            say(problem or "The save couldn't be kept.")
            return
        end
        cards = SavesStore.all()
        picked = card
        view = { section = "map" }
        nameField.text = ""
        refresh()
        say(`Saved {card.name}: {count(card.things, "thing", "things")}.`)
    end

    local function isWhole(state: Saving)
        local made = state.made
        if made and state.count == made.parts then
            keep(state, made)
        end
    end

    Net.listen(Shared.SaveMade, function(made: Shared.SaveMade)
        local state = saving
        if not state or state.ask ~= made.ask then
            return
        end
        if made.problem ~= "" then
            saving = nil
            say(made.problem)
            return
        end
        state.made = made
        isWhole(state)
    end)

    Net.listen(Shared.SavePart, function(piece: Shared.SavePart)
        local state = saving
        if not state or state.ask ~= piece.ask then
            return
        end
        if state.pieces[piece.part] == nil then
            state.count += 1
        end
        state.pieces[piece.part] = piece.text
        isWhole(state)
    end)

    saveMine.pressed:connect(function()
        local _, mapName = currentMap()
        local name = string.sub(trimmed(nameField.text), 1, NAME_LETTERS)
        nextAsk += 1
        saving = {
            ask = nextAsk,
            name = if name ~= "" then name else `{if mapName ~= "" then mapName else "Build"} {os.date("%H:%M")}`,
            made = nil,
            pieces = {},
            count = 0,
        }
        Net.send(Shared.SaveMine, { ask = nextAsk })
    end)

    -- ============================================================
    -- 5. Loading and deleting
    -- ============================================================

    local loading: { ask: number, name: string }? = nil

    local function load(atCrosshair: boolean)
        local save = picked
        if not save then
            return
        end
        local text = SavesStore.textOf(save.id)
        if not text then
            say("That save is gone.")
            return
        end
        nextAsk += 1
        local pieces = Shared.cut(text)
        for part, piece in pieces do
            Net.send(Shared.LoadPart, { ask = nextAsk, part = part, parts = #pieces, text = piece })
        end
        loading = { ask = nextAsk, name = save.name }
        Net.send(Shared.Load, { ask = nextAsk, atCrosshair = atCrosshair, name = save.name })
    end

    Net.listen(Shared.Loaded, function(loaded: Shared.Loaded)
        local state = loading
        if not state or state.ask ~= loaded.ask then
            return
        end
        loading = nil
        if loaded.problem ~= "" then
            say(loaded.problem)
            return
        end
        local text = `Loaded {state.name}: {count(loaded.things, "thing", "things")}.`
        if loaded.skipped > 0 then
            text ..= ` {count(loaded.skipped, "thing was", "things were")} left out: this server doesn't have its mod or didn't allow it.`
        end
        say(text)
    end)

    loadHere.pressed:connect(function()
        load(false)
    end)
    loadAim.pressed:connect(function()
        load(true)
    end)
    delete.pressed:connect(function()
        local save = picked
        if not save then
            return
        end
        if not isDeleteArmed then
            isDeleteArmed = true
            delete.text = DELETE_AGAIN
            return
        end
        isDeleteArmed = false
        SavesStore.remove(save.id)
        picked = nil
        cards = SavesStore.all()
        refresh()
        say(`Deleted {save.name}.`)
    end)

    Layout.onRefresh(function()
        panel.height = Layout.BODY_HEIGHT
        indexColumn.width = Layout.INDEX_WIDTH
        indexColumn.height = Layout.BODY_HEIGHT
        gridColumn.width = Layout.GRID_WIDTH
        gridColumn.height = Layout.BODY_HEIGHT
        side.width = Layout.TOOLS_WIDTH
        side.height = Layout.BODY_HEIGHT
        nothing.width = Layout.GRID_WIDTH - 2 * Layout.TEXT_EDGE
        sideWidth = Layout.TOOLS_WIDTH - 2 * Layout.TEXT_EDGE
        halfWidth = (sideWidth - Layout.SMALL_GAP) / 2
        for _, widget in { title, facts, loadHere, nameField, saveMine } :: { any } do
            widget.width = sideWidth
        end
        loadAim.width = halfWidth
        delete.width = halfWidth
        if panel.visible then
            refresh()
        end
    end)

    local function show()
        cards = SavesStore.all()
        isDeleteArmed = false
        refresh()
    end

    local function search(text: string)
        searchText = trimmed(text)
        refresh()
    end

    return { panel = panel, show = show, search = search }
end

return table.freeze({ build = build })
