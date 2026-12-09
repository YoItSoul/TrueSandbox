--!strict

-- ============================================================
-- The spawn menu: the Saves tab
-- ============================================================
-- Whole-map saves, for the host (or with Base's admin mod, anyone
-- with its map power), in three columns like the other tabs:
--
--   index   This map and Every map, then each map saved on
--   cards   one card a save: its picture, name, how many things,
--           and when it was made, newest first
--   side    the picked save: its name, what it holds, where and when
--           it was made, and the mods it needs; Load and Delete; then
--           a name box and Save this map
--
-- Save this map saves everything in the world that isn't the map's
-- own, from everyone (server/saves.luau). Load starts the save's map
-- again for everyone and puts it all back. The saves live on the
-- server; this tab only sees their cards. Delete asks once more
-- before a save is gone for good. The search box finds saves by name
-- while this tab is open.
--
-- On a controller the d-pad goes from the index to the cards and on
-- to the buttons, and back the same way.
-- ============================================================

local Inset = require("./inset")
local Layout = require("./layout")
local Shared = require("../../shared/saves")

local CARD_WIDTH = 180
local PICTURE_HEIGHT = 112
local CARD_TEXT = 46
local COUNT_WIDTH = 40
local MOST_MAP_ROWS = 40
local NAME_LETTERS = 40
local DELETE_AGAIN = "Press again to delete"

type View = { section: "map" | "all" | "other", map: string? }

-- A save as the server lists it.
type Card = {
    id: string,
    name: string,
    map: string,
    mapName: string,
    made: number,
    things: number,
    joints: number,
    picture: string,
    needs: string,
}

export type SavesPage = {
    panel: UIPanel,
    show: () -> (),
    search: (text: string) -> (),
}

type IndexRow = { card: UICard, name: UILabel, count: UILabel, view: View }
type SaveCard = { card: UICard, picture: UIImage, letter: UILabel, name: UILabel, about: UILabel, save: Card? }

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

-- A card's picture: the save's biggest things as the server listed
-- them (JSON), for UI.image's `group`, leaving out models this game
-- doesn't have.
local function groupOf(picture: string): { ModelPreviewPart }
    local parts: { ModelPreviewPart } = {}
    local listed = if picture ~= "" then Json.decode(picture) else nil
    if type(listed) ~= "table" then
        return parts
    end
    for _, part: any in listed :: { any } do
        if type(part) == "table" and type(part.m) == "string" and Models.get(part.m) ~= nil then
            local o = if type(part.o) == "table" then part.o else {}
            local r = if type(part.r) == "table" then part.r else {}
            table.insert(parts, {
                model = part.m,
                offset = vector.create(tonumber(o[1]) or 0, tonumber(o[2]) or 0, tonumber(o[3]) or 0),
                rotation = vector.create(tonumber(r[1]) or 0, tonumber(r[2]) or 0, tonumber(r[3]) or 0),
            })
        end
    end
    return parts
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
    local cards: { Card } = {}
    local view: View = { section = "map" }
    local picked: Card? = nil
    local searchText = ""
    local isDeleteArmed = false
    local wasSaving = false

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
    local twoButtons = UI.panel({ parent = sideColumn, layout = "row", gap = Layout.SMALL_GAP })
    local halfWidth = (sideWidth - Layout.SMALL_GAP) / 2
    local load = UI.button({ parent = twoButtons, text = "Load", style = "primary", width = halfWidth })
    local delete = UI.button({ parent = twoButtons, text = "Delete", style = "quiet", width = halfWidth })
    local loadNote = UI.label({ parent = sideColumn, text = "Loading starts its map again for everyone.", role = "small", width = sideWidth })
    UI.panel({ parent = sideColumn, box = "none", width = sideWidth, height = Layout.GAP })
    UI.label({ parent = sideColumn, text = "Save", role = "label", width = sideWidth })
    local nameField = UI.textField({ parent = sideColumn, placeholder = "name this save", width = sideWidth })
    local saveMap = UI.button({ parent = sideColumn, text = "Save this map", width = sideWidth })

    -- ============================================================
    -- 3. Showing the saves
    -- ============================================================

    local function isShown(save: Card, mapId: string): boolean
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

    local function showCard(saveCard: SaveCard, save: Card)
        saveCard.save = save
        local parts = groupOf(save.picture)
        local hasModel = #parts > 0
        saveCard.picture.visible = hasModel
        if hasModel then
            saveCard.picture.group = parts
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

    local function showSide()
        local save = picked
        twoButtons.visible = save ~= nil
        loadNote.visible = save ~= nil
        if not save then
            title.text = "No save picked"
            facts.text = "Pick a save to load it, or name this map as it is and save it."
            return
        end
        title.text = UI.fit(save.name, sideWidth, { textSize = UI.getTheme().sizes.headingText })
        local lines = {
            `{count(save.things, "thing", "things")}, {count(save.joints, "joint", "joints")}`,
            `{save.mapName}, made {whenText(save.made)}`,
        }
        if save.needs ~= "" then
            table.insert(lines, `Needs: {save.needs}`)
        end
        facts.text = table.concat(lines, "\n")
        delete.text = if isDeleteArmed then DELETE_AGAIN else "Delete"
    end

    -- Right from the end of each row of cards goes to the side's first
    -- button; Left from the side goes back to the picked card.
    local function linkFocus(shown: { SaveCard }, columns: number)
        local sideFirst: UIWidget = if picked then load else nameField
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
        for _, widget in { load, nameField, saveMap } :: { UIWidget } do
            widget:setFocusNext("left", back)
        end
        load:setFocusNext("right", delete)
        delete:setFocusNext("left", load)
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
                stillThere = stillThere or save.id == (picked :: Card).id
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
        showSide()
        linkFocus(shown, columns)
    end

    -- ============================================================
    -- 4. Saving, loading, and deleting
    -- ============================================================
    -- The server does each and answers with the list and a note.

    Net.listen(Shared.SavesList, function(list: Shared.SavesList)
        local fresh: { Card } = {}
        for place, id in list.ids do
            table.insert(fresh, {
                id = id,
                name = list.names[place] or "",
                map = list.maps[place] or "",
                mapName = list.mapNames[place] or "",
                made = list.made[place] or 0,
                things = list.things[place] or 0,
                joints = list.joints[place] or 0,
                picture = list.pictures[place] or "",
                needs = list.needs[place] or "",
            })
        end
        local newest = fresh[1]
        local isNew = newest ~= nil and (cards[1] == nil or cards[1].id ~= newest.id)
        cards = fresh
        if isNew and newest and wasSaving then
            picked = newest
            view = { section = "map" }
            nameField.text = ""
        end
        wasSaving = false
        if panel.visible then
            refresh()
        end
    end)

    Net.listen(Shared.SavesNote, function(note: { text: string })
        say(note.text)
    end)

    saveMap.pressed:connect(function()
        wasSaving = true
        Net.send(Shared.SaveMap, { name = string.sub(trimmed(nameField.text), 1, NAME_LETTERS * 4) })
    end)

    load.pressed:connect(function()
        local save = picked
        if save then
            Net.send(Shared.LoadSave, { id = save.id })
        end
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
        picked = nil
        Net.send(Shared.DeleteSave, { id = save.id })
        -- Load and Delete go with the save, so a controller would be
        -- left on nothing: the name box stays, with Save this map under.
        nameField:focus()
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
        for _, widget in { title, facts, loadNote, nameField, saveMap } :: { any } do
            widget.width = sideWidth
        end
        load.width = halfWidth
        delete.width = halfWidth
        if panel.visible then
            refresh()
        end
    end)

    local function show()
        isDeleteArmed = false
        refresh()
        Net.send(Shared.AskSaves, {})
    end

    local function search(text: string)
        searchText = trimmed(text)
        refresh()
    end

    return { panel = panel, show = show, search = search }
end

return table.freeze({ build = build })
