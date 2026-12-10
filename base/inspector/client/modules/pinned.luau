--!strict

-- ============================================================
-- The Inspector: a thing pinned in a window
-- ============================================================
-- `inspector_pin` pins what you look at: a window on the right holds
-- it still while you look around, laid out as a tree (UI.tree) you
-- can open and close:
--
--   crate_large   #42
--   > What it is        its model, which mod made it, whose it is
--   > Where it is       where it is, how it's turned, how fast it goes
--   > Body              mass, frozen, how well it floats, soft, bones
--   > Looks             color, material, light, and each part
--   > Tags (2)
--   > Values (3)        the values this game can see, by key
--   > Joints (1)
--       Weld to #43 crate_small
--
-- Pick a joint and its line on the thing turns bold. Open it
-- (double click, Enter, or the controller's confirm button) and the
-- window pins the thing at its other end, so you can walk along a
-- contraption one joint at a time.
--
-- The window has buttons, so the game frees your mouse while it's
-- open. Copy copies what it shows, Its mod opens the Mods window at
-- the mod that made it, and Done (or `inspector_pin` again) closes
-- it. Twice a second it reads the thing again, keeping the branches
-- you opened or closed as they are.
-- ============================================================

local WINDOW_WIDTH = 560
local TREE_HEIGHT = 520
local REFRESH_SECONDS = 0.5
local BUTTON_WIDTH = 150
local JOINT_LINE: LineOptions = { width = 0.008, color = { r = 0.3, g = 0.9, b = 1, a = 1 }, onTop = true }
local PICKED_LINE: LineOptions = { width = 0.03, color = { r = 1, g = 0.8, b = 0.2, a = 1 }, onTop = true }
-- Branches that start open: what it holds, and what it's joined to.
-- The heading already names the model.
local STARTS_OPEN = { values = true, joints = true }

export type Pinned = {
    pin: (entity: Entity) -> (),
    close: () -> (),
    isOpen: () -> boolean,
    draw: () -> (),
}

-- Rounded, and never "-0".
local function round(value: number, places: number): string
    local text = string.format(`%.{places}f`, value)
    return if tonumber(text) == 0 then string.format(`%.{places}f`, 0) else text
end

local function three(value: vector, places: number): string
    return `{round(value.x, places)}, {round(value.y, places)}, {round(value.z, places)}`
end

local function leaf(id: string, text: string): UITreeItem
    return { id = id, text = text }
end

-- ============================================================
-- 1. What the tree says
-- ============================================================

local function whatItIs(entity: Entity): { UITreeItem }
    local owner = entity.owner
    return {
        leaf("what.model", `Model: {entity.model}`),
        leaf("what.mod", `Made by: {entity.mod or "the game"}`),
        leaf("what.owner", `Whose: {if owner then owner.shownName else "nobody's"}`),
    }
end

local function whereItIs(entity: Entity): { UITreeItem }
    local distance = vector.magnitude(entity.position - LocalPlayer.eyePosition)
    return {
        leaf("where.position", `Position: {three(entity.position, 2)}`),
        leaf("where.turned", `Turned: {three(entity.rotation, 0)} degrees`),
        leaf("where.speed", `Speed: {round(vector.magnitude(entity.velocity), 1)} m/s`),
        leaf("where.distance", `From you: {round(distance, 1)} m`),
    }
end

local function body(entity: Entity): { UITreeItem }
    local items = {
        leaf("body.mass", `Mass: {round(entity.mass, 1)} kg`),
        leaf("body.frozen", if entity.frozen then "Frozen in place" else "Free to move"),
        leaf("body.floats", `Floats: {round(entity.buoyancy, 2)} times its own`),
        leaf("body.soft", if entity.soft then "Soft" else "Solid"),
    }
    if entity.isRagdoll then
        table.insert(items, leaf("body.bones", `A ragdoll with {#entity.bones} bones`))
    end
    return items
end

local function looks(entity: Entity): { UITreeItem }
    local color = entity.color
    local light = entity.light
    local items = {
        leaf("looks.color", if color then `Color: {round(color.r, 2)}, {round(color.g, 2)}, {round(color.b, 2)}` else "Color: its model's own"),
        leaf("looks.material", `Material: {entity.material or "its model's own"}`),
        leaf("looks.light", if light then `Light: a {light.kind} light, {round(light.range, 1)} m` else "Light: none"),
    }
    local parts = entity.parts
    local names: { string } = {}
    for name in parts do
        table.insert(names, name :: string)
    end
    table.sort(names)
    for _, name in names do
        table.insert(items, leaf(`looks.part.{name}`, `Part {name}: {parts[name] or ""}`))
    end
    return items
end

-- A value as text: plain values as they are, a thing by its id and
-- model, and a table as JSON, cut short if it's long.
local LONGEST_VALUE = 60

local function shownValue(value: (JsonValue | Entity)?): string
    if value == nil then
        return "nothing"
    elseif typeof(value) == "Entity" then
        local thing = value :: Entity
        return `#{thing.id} {thing.model}`
    elseif type(value) == "table" then
        local text = Json.encode(value :: JsonValue)
        return if #text > LONGEST_VALUE then string.sub(text, 1, LONGEST_VALUE) .. "..." else text
    end
    return tostring(value)
end

-- The values this game can see: those shown to everyone, and those
-- shown to you when it's yours. The rest stay on the server.
local function values(entity: Entity): { UITreeItem }
    local items = {}
    for _, key in entity:valueKeys() do
        table.insert(items, leaf(`values.{key}`, `{key} = {shownValue(entity:getValue(key))}`))
    end
    return items
end

local function tags(entity: Entity): { UITreeItem }
    local items = {}
    for index, tag in entity.tags do
        table.insert(items, leaf(`tags.{index}`, tag))
    end
    return items
end

local function jointsOf(entity: Entity): ({ UITreeItem }, { [string]: Joint })
    local items, byId = {}, {}
    for index, joint in Physics.jointsOf(entity) do
        local other = if joint.first == entity then joint.second else joint.first
        local kind = string.upper(string.sub(joint.kind, 1, 1)) .. string.sub(joint.kind, 2)
        local id = `joints.{index}`
        byId[id] = joint
        table.insert(items, leaf(id, `{kind} to #{other.id} {other.model}`))
    end
    return items, byId
end

local function branch(id: string, text: string, children: { UITreeItem }, opens: { [string]: boolean }): UITreeItem
    local isOpen = opens[id]
    if isOpen == nil then
        isOpen = STARTS_OPEN[id] == true
    end
    return { id = id, text = text, children = children, open = isOpen }
end

local function itemsFor(entity: Entity, opens: { [string]: boolean }): ({ UITreeItem }, { [string]: Joint })
    local joints, byId = jointsOf(entity)
    local tagItems = tags(entity)
    local valueItems = values(entity)
    return {
        branch("what", "What it is", whatItIs(entity), opens),
        branch("where", "Where it is", whereItIs(entity), opens),
        branch("body", "Body", body(entity), opens),
        branch("looks", "Looks", looks(entity), opens),
        branch("tags", `Tags ({#tagItems})`, tagItems, opens),
        branch("values", `Values ({#valueItems})`, valueItems, opens),
        branch("joints", `Joints ({#joints})`, joints, opens),
    },
        byId
end

-- The tree as text, one line each, indented under its branch.
local function asText(heading: string, items: { UITreeItem }): string
    local lines = { heading }
    for _, item in items do
        table.insert(lines, item.text)
        for _, child in item.children or {} do
            table.insert(lines, `  {child.text}`)
        end
    end
    return table.concat(lines, "\n")
end

-- ============================================================
-- 2. The window
-- ============================================================

local function build(): Pinned
    local theme = UI.getTheme()
    local inside = WINDOW_WIDTH - 2 * theme.sizes.gapHuge
    local window = UI.window({
        title = "Inspector",
        anchor = "top_right",
        offset = { x = -theme.sizes.gapLarge, y = 160 },
        width = WINDOW_WIDTH,
        closable = true,
        resizable = false,
        visible = false,
    })
    local heading = UI.label({ parent = window, text = "", role = "heading", width = inside })
    local tree = UI.tree({ parent = window, items = {}, width = inside, height = TREE_HEIGHT })
    local row = UI.panel({ parent = window, layout = "row", gap = theme.sizes.gapSmall })
    local copy = UI.button({ parent = row, text = "Copy", width = BUTTON_WIDTH })
    local itsMod = UI.button({ parent = row, text = "Its mod", width = BUTTON_WIDTH })
    local done = UI.button({ parent = row, text = "Done", style = "primary", width = BUTTON_WIDTH })

    local pinned: Entity? = nil
    local opens: { [string]: boolean } = {}
    local joints: { [string]: Joint } = {}
    local picked: string? = nil
    local shownText = ""

    local function refresh()
        local entity = pinned
        if not entity or not window.visible then
            return
        end
        if not entity:isValid() then
            heading.text = "It's gone."
            tree.items = {}
            joints = {}
            return
        end
        heading.text = `{entity.model}   #{entity.id}`
        local items, byId = itemsFor(entity, opens)
        joints = byId
        tree.items = items
        shownText = asText(heading.text, items)
    end

    -- The window is read again twice a second, only while it's open.
    local refreshTimer: Connection? = nil

    local function pin(entity: Entity)
        pinned = entity
        opens = {}
        picked = nil
        window.visible = true
        if not refreshTimer then
            refreshTimer = Timers.every(REFRESH_SECONDS, refresh)
        end
        refresh()
        tree.selected = nil
        tree:focus()
    end

    local function close()
        window.visible = false
        pinned = nil
        if refreshTimer then
            refreshTimer:disconnect()
            refreshTimer = nil
        end
    end

    tree.openChanged:connect(function(id, isOpen)
        opens[id] = isOpen
    end)
    tree.selectionChanged:connect(function(id)
        picked = id
    end)
    tree.itemPressed:connect(function(id)
        local joint = joints[id]
        local entity = pinned
        if joint and entity then
            pin(if joint.first == entity then joint.second else joint.first)
        end
    end)
    copy.pressed:connect(function()
        if shownText ~= "" then
            UI.copy(shownText)
        end
    end)
    itsMod.pressed:connect(function()
        local entity = pinned
        if entity and entity:isValid() and entity.mod then
            UI.openMods(entity.mod)
        end
    end)
    done.pressed:connect(close)
    window.closed:connect(close)

    -- The pinned thing's joints, the picked one bold.
    local function draw()
        local entity = pinned
        if not entity or not window.visible or not entity:isValid() then
            return
        end
        for id, joint in joints do
            if joint:isValid() then
                Lines.draw(joint.first.position, joint.second.position, if id == picked then PICKED_LINE else JOINT_LINE)
            end
        end
    end

    return {
        pin = pin,
        close = close,
        isOpen = function(): boolean
            return window.visible
        end,
        draw = draw,
    }
end

return table.freeze({ build = build })
