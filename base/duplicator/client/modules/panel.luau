--!strict

-- ============================================================
-- The duplicator: its panel in the spawn menu
-- ============================================================
-- With the duplicator picked, the spawn menu's tools column shows our
-- panel beside the tool list. The menu says where its settings area
-- is ("spawn_menu:tool_area"); the tool gun leaves it to us, since we
-- posted "tools:own_card" (modules/tool.luau). From the top:
--
--   Save           keeps what you copied as a file, in one click
--   FILES          your files, in folders. Click one to pick it, Open
--                  to put it in the duplicator, and right click (Y
--                  on a controller) for Preview, Rename, Move, Share
--                  to Public, and Delete. On a server with a public
--                  folder, its files are under Public
--   PASTE          the paste options: the tool's own settings,
--                  changed through the tool gun ("tools:set")
--   SPAWNER        the key and delays a contraption spawner gets
--                  when Reload makes one
-- ============================================================

local Shared = require("../../shared/duplicator")
local Tool = require("./tool")
local Files = require("./files")

type Area = { shown: boolean, x: number, y: number, width: number, height: number }
type Editing = "rename" | "move"

local TEXT_EDGE = 10
local ROW = 28
local PREVIEW = 150
local KB = 1024
local MINE = { "Preview", "Rename", "Move", "Delete" }
local MINE_SHARED = { "Preview", "Rename", "Move", "Share to Public", "Delete" }
local PUBLIC_PREFIX = "public:"
local PUBLIC_FOLDER = "public_folder"

local area: Area = { shown = false, x = 0, y = 0, width = 0, height = 0 }
local madeFor = ""
local copyName = ""
local selected: string? = nil
local editing: Editing? = nil

type Widgets = {
    panel: UIPanel,
    copyName: UILabel,
    tree: UITree,
    info: UILabel,
    open: UIButton,
    editRow: UIPanel,
    editField: UITextField,
    preview: UIImage?,
    previewRow: UIPanel,
    where: UICheckbox,
    frozen: UIDropdown,
    ghost: UISlider,
    turn: UISlider,
    height: UISlider,
    spawnKey: UIButton,
    spawnDelay: UISlider,
    undoDelay: UISlider,
}

local widgets: Widgets? = nil
local isPickingKey = false
local applied: { [string]: any } = {} -- the values the option widgets were last set to
local actions = UI.menu({ items = MINE })

-- ============================================================
-- 1. The files
-- ============================================================

local function sizeOf(bytes: number): string
    if bytes < KB * KB then
        return `{math.max(1, math.floor(bytes / KB))} KB`
    end
    return string.format("%.1f MB", bytes / KB / KB)
end

type Described = { things: number, joints: number, date: string, bytes: number }

local function describe(entry: Described): string
    local things = if entry.things == 1 then "1 thing" else `{entry.things} things`
    local joints = if entry.joints == 1 then "1 joint" else `{entry.joints} joints`
    return `{things}, {joints} · {entry.date} · {sizeOf(entry.bytes)}`
end

-- A public file's id in the tree is "public:" and the server's id.
local function publicId(id: string?): string?
    if id and string.sub(id, 1, #PUBLIC_PREFIX) == PUBLIC_PREFIX then
        return string.sub(id, #PUBLIC_PREFIX + 1)
    end
    return nil
end

local function publicItem(): UITreeItem?
    if not Files.isPublicOn() then
        return nil
    end
    local children: { UITreeItem } = {}
    for _, file in Files.public() do
        table.insert(children, { id = PUBLIC_PREFIX .. file.id, text = `{file.name} ({file.author})` })
    end
    return { id = PUBLIC_FOLDER, text = "Public", children = children, open = false }
end

-- The tree: files outside folders first, then each folder.
local function treeItems(): { UITreeItem }
    local loose: { UITreeItem } = {}
    local folders: { [string]: { UITreeItem } } = {}
    local order: { string } = {}
    for _, entry in Files.all() do
        local item: UITreeItem = { id = entry.id, text = entry.name }
        if entry.folder == "" then
            table.insert(loose, item)
            continue
        end
        if not folders[entry.folder] then
            folders[entry.folder] = {}
            table.insert(order, entry.folder)
        end
        table.insert(folders[entry.folder], item)
    end
    table.sort(order)
    local items: { UITreeItem } = {}
    for _, folder in order do
        table.insert(items, { id = `folder:{folder}`, text = folder, children = folders[folder], open = true })
    end
    for _, item in loose do
        table.insert(items, item)
    end
    local public = publicItem()
    if public then
        table.insert(items, public)
    end
    return items
end

-- What the info line says about the picked file, and whether it opens.
local function infoOf(id: string?): (string?, boolean)
    local shared = publicId(id)
    local file = if shared then Files.findPublic(shared) else nil
    if file then
        return `By {file.author} · {describe(file)}`, true
    end
    local entry = if id then Files.find(id) else nil
    return if entry then describe(entry) else nil, entry ~= nil
end

local function refreshFiles()
    local shown = widgets
    if not shown then
        return
    end
    shown.tree.items = treeItems()
    local info, opens = infoOf(selected)
    shown.info.text = info or "Save a copy to keep it here."
    shown.open.enabled = opens
end

local function showPreview(id: string?)
    local shown = widgets :: Widgets
    if shown.preview then
        (shown.preview :: UIImage):destroy()
        shown.preview = nil
    end
    shown.previewRow.visible = id ~= nil
    if id then
        shown.preview = UI.image({ parent = shown.previewRow, group = Files.partsOf(id), width = PREVIEW, height = PREVIEW })
    end
end

local function startEditing(kind: Editing)
    local shown = widgets :: Widgets
    local entry = if selected then Files.find(selected) else nil
    if not entry then
        return
    end
    editing = kind
    shown.editRow.visible = true
    shown.editField.text = if kind == "rename" then entry.name else entry.folder
    shown.editField:focus()
end

local function finishEditing(text: string)
    local shown = widgets :: Widgets
    if selected and editing == "rename" then
        Files.rename(selected, text)
    elseif selected and editing == "move" then
        Files.move(selected, text)
    end
    editing = nil
    shown.editRow.visible = false
end

actions.chosen:connect(function(choice: number)
    local action = actions.items[choice]
    local shared = publicId(selected)
    if not selected then
        return
    end
    if shared then
        if action == "Delete" then
            Files.deletePublic(shared)
        end
        return
    end
    if action == "Share to Public" then
        Files.share(selected :: string)
    elseif action == "Preview" then
        showPreview(selected)
    elseif action == "Rename" then
        startEditing("rename")
    elseif action == "Move" then
        startEditing("move")
    elseif action == "Delete" then
        Files.delete(selected :: string)
        selected = nil
        showPreview(nil)
    end
end)

-- ============================================================
-- 2. Making the panel
-- ============================================================

local function heading(parent: UIParent, text: string)
    UI.label({ parent = parent, text = text, role = "caption" })
end

local function makeFiles(column: UIParent, width: number): (UITree, UILabel, UIButton)
    heading(column, "FILES")
    local tree = UI.tree({ parent = column, items = {}, width = width, height = math.max(ROW * 3, area.height * 0.3) })
    local function isFile(id: string): boolean
        local shared = publicId(id)
        return Files.find(id) ~= nil or (shared ~= nil and Files.findPublic(shared) ~= nil)
    end
    tree.itemPressed:connect(function(id: string)
        if isFile(id) then
            selected = id
            refreshFiles()
        end
    end)
    tree.itemSecondaryPressed:connect(function(id: string)
        if not isFile(id) then
            return
        end
        selected = id
        refreshFiles()
        local shared = publicId(id)
        local file = if shared then Files.findPublic(shared) else nil
        if shared and not (file and file.mayDelete) then
            return
        end
        actions.items = if shared then { "Delete" } elseif Files.isPublicOn() then MINE_SHARED else MINE
        actions:open()
    end)
    local info = UI.label({ parent = column, text = "", width = width, role = "caption" })
    local open = UI.button({ parent = column, text = "Open", enabled = false })
    open.pressed:connect(function()
        local shared = publicId(selected)
        if shared then
            Files.openPublic(shared)
            Tool.pick()
        elseif selected then
            Files.open(selected)
            Tool.pick()
        end
    end)
    return tree, info, open
end

local function makeOptions(column: UIParent, width: number)
    heading(column, "PASTE")
    local where = UI.checkbox({ parent = column, text = "Where it was" })
    where.changed:connect(function(isOn: boolean)
        Tool.set("where", isOn)
    end)
    UI.label({ parent = column, text = "Frozen after" })
    local frozen = UI.dropdown({ parent = column, options = Shared.FROZEN_CHOICES, width = width })
    frozen.changed:connect(function(choice: number)
        Tool.set("frozen", choice)
    end)
    local function slider(title: string, id: string, low: number, high: number, step: number): UISlider
        UI.label({ parent = column, text = title })
        local made = UI.slider({ parent = column, min = low, max = high, step = step, width = width })
        made.changed:connect(function(value: number)
            Tool.set(id, value)
        end)
        return made
    end
    return where, frozen, slider("Ghost", "ghost", 0, 100, 5), slider("Turn", "turn", -180, 180, 1), slider("Height", "height", -5, 10, 0.25)
end

-- The spawner's key: click the button, then press a key. Backspace
-- means no key, and Escape keeps the old one.
local function keyText(key: string): string
    return if key ~= "" then key else "None"
end

Events.KeyPressed:connect(function(key: string)
    local shown = widgets
    if not isPickingKey or not shown then
        return
    end
    isPickingKey = false
    if key == "Backspace" then
        Tool.set("spawnKey", "")
    elseif key ~= "Escape" then
        Tool.set("spawnKey", key)
    end
    shown.spawnKey.text = keyText(if key == "Escape" then Tool.get("spawnKey", "") else (if key == "Backspace" then "" else key))
end)

local function makeSpawner(column: UIParent, width: number): (UIButton, UISlider, UISlider)
    heading(column, "SPAWNER")
    UI.label({ parent = column, text = "Reload makes a spawner of your copy." })
    UI.label({ parent = column, text = "Spawner key" })
    local key = UI.button({ parent = column, text = keyText(Tool.get("spawnKey", "")) })
    key.pressed:connect(function()
        isPickingKey = true
        key.text = "Press a key..."
    end)
    local function slider(title: string, id: string, high: number, step: number): UISlider
        UI.label({ parent = column, text = title })
        local made = UI.slider({ parent = column, min = 0, max = high, step = step, width = width })
        made.changed:connect(function(value: number)
            Tool.set(id, value)
        end)
        return made
    end
    return key, slider("Spawn delay (s)", "spawnDelay", 60, 0.5), slider("Undo delay (s, 0 keeps it)", "undoDelay", 600, 1)
end

local function make()
    if widgets then
        (widgets :: Widgets).panel:destroy()
    end
    local width = area.width - 3 * TEXT_EDGE
    local panel = UI.panel({ anchor = "top_left", offset = { x = area.x + TEXT_EDGE, y = area.y }, box = "none", visible = false })
    local scroll = UI.scroll({ parent = panel, width = area.width - TEXT_EDGE, height = area.height })
    -- A column straight in a scroll is stretched to the scroll's width,
    -- and its sliders with it, up to the window's edge. In a row it
    -- keeps the width we give its parts, with room for the scroll bar.
    local holder = UI.panel({ parent = scroll, layout = "row", box = "none", gap = 0 })
    local column = UI.panel({ parent = holder, box = "none", gap = UI.getTheme().sizes.gapSmall })
    heading(column, "DUPLICATOR")
    local saveRow = UI.panel({ parent = column, layout = "row", box = "none" })
    local save = UI.button({ parent = saveRow, text = "Save" })
    save.pressed:connect(function()
        Net.send(Shared.SaveAsked, {})
    end)
    local name = UI.label({ parent = saveRow, text = "", width = width - 80 })
    local tree, info, open = makeFiles(column, width)
    local editRow = UI.panel({ parent = column, layout = "row", box = "none", visible = false })
    local editField = UI.textField({ parent = editRow, width = width - 60 })
    editField.submitted:connect(finishEditing)
    local done = UI.button({ parent = editRow, text = "OK" })
    done.pressed:connect(function()
        finishEditing(editField.text)
    end)
    local previewRow = UI.panel({ parent = column, box = "none", visible = false })
    local where, frozen, ghost, turn, height = makeOptions(column, width)
    local spawnKey, spawnDelay, undoDelay = makeSpawner(column, width)
    -- Down from the last slider goes round to Save at the top, as a
    -- list does, instead of staying put at the bottom of the menu.
    undoDelay:setFocusNext("down", save)
    -- A controller crossing over from the tool list comes in at Save,
    -- not at whatever row is level with the Duplicator's.
    panel:setFocusEntry(save)
    widgets = {
        panel = panel, copyName = name, tree = tree, info = info, open = open,
        editRow = editRow, editField = editField, preview = nil, previewRow = previewRow,
        where = where, frozen = frozen, ghost = ghost, turn = turn, height = height,
        spawnKey = spawnKey, spawnDelay = spawnDelay, undoDelay = undoDelay,
    }
    madeFor = `{area.width}x{area.height}`
    applied = {}
    refreshFiles()
end

-- ============================================================
-- 3. Keeping it up to date
-- ============================================================

-- The options follow the tool gun's values, whichever menu or key
-- changed them. Each widget is set only when its value changes, so
-- one being dragged isn't pulled back.

local function apply(id: string, default: any, put: (any) -> ())
    local value = Tool.get(id, default)
    if applied[id] ~= value then
        applied[id] = value
        put(value)
    end
end

local function follow(shown: Widgets)
    shown.copyName.text = if copyName ~= "" then copyName else "Nothing copied yet"
    apply("where", false, function(value)
        shown.where.checked = value == true
    end)
    apply("frozen", 1, function(value)
        shown.frozen.selected = value
    end)
    apply("ghost", 100, function(value)
        shown.ghost.value = value
    end)
    apply("turn", 0, function(value)
        shown.turn.value = value
    end)
    apply("height", 0, function(value)
        shown.height.value = value
    end)
    apply("spawnKey", "", function(value)
        if not isPickingKey then
            shown.spawnKey.text = keyText(value)
        end
    end)
    apply("spawnDelay", 0, function(value)
        shown.spawnDelay.value = value
    end)
    apply("undoDelay", 0, function(value)
        shown.undoDelay.value = value
    end)
end

local function show()
    local isShown = area.shown and Tool.picked()
    if isShown and madeFor ~= `{area.width}x{area.height}` then
        make()
    end
    local shown = widgets
    if not shown then
        return
    end
    shown.panel.visible = isShown
    shown.panel.offset = { x = area.x + TEXT_EDGE, y = area.y }
    if isShown then
        follow(shown)
    end
end

-- While the area shows, the panel is looked at each frame; while
-- it's hidden, nothing runs.
local areaFrames: Connection? = nil
local function followArea()
    if area.shown and not areaFrames then
        areaFrames = Events.Update:connect(show)
    elseif not area.shown and areaFrames then
        areaFrames:disconnect()
        areaFrames = nil
    end
end

Messages.listen("spawn_menu:tool_area", function(data: any)
    if type(data) ~= "table" then
        return
    end
    local function number(value: any): number
        return if type(value) == "number" then value else 0
    end
    area = {
        shown = data.shown == true,
        x = number(data.x),
        y = number(data.y),
        width = math.max(number(data.width), 1),
        height = math.max(number(data.height), 1),
    }
    show()
    followArea()
end)
Files.onChanged(refreshFiles)

-- A copy only has a name once it's saved or opened from a file; until
-- then the panel says what's in it.
local function setCopy(name: string, things: number, joints: number)
    local thingWords = if things == 1 then "1 thing" else `{things} things`
    local jointWords = if joints == 1 then "1 joint" else `{joints} joints`
    copyName = if name ~= "" then name else `{thingWords}, {jointWords}`
end

return table.freeze({ setCopy = setCopy })
