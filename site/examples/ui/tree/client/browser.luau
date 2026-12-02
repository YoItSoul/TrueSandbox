--!strict

-- Each item's id is its path, so it's unique and says where it is.
local function script(folder: string, name: string): UITreeItem
    return { id = `{folder}/{name}`, text = name }
end

local items: { UITreeItem } = {
    { id = "client", text = "client", children = {
        script("client", "hud.luau"),
        script("client", "menu.luau"),
    } },
    { id = "server", text = "server", children = {
        script("server", "round.luau"),
        script("server", "scores.luau"),
        { id = "server/modules", text = "modules", children = {
            script("server/modules", "teams.luau"),
        } },
    } },
    { id = "shared", text = "shared", children = {
        script("shared", "settings.luau"),
    } },
}

local window = UI.window({ title = "My mod's scripts", width = 520, height = 560, gap = 12 })
local tree = UI.tree({
    parent = window,
    grow = true,
    items = items,
    -- Picking it opens server and server/modules above it.
    selected = "server/modules/teams.luau",
})
local picked = UI.label({ parent = window, text = "", role = "small" })

local function describe(id: string?)
    picked.text = if id then `Picked {id}` else "Nothing picked"
end

tree.selectionChanged:connect(describe)
tree.itemPressed:connect(function(id)
    Log.info(`Open {id}`)
end)
describe(tree.selected)
