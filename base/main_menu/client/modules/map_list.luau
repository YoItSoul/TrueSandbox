--!strict

-- ============================================================
-- The main menu: the maps
-- ============================================================
-- A row for each map that fits the picked game mode, from
-- Session.maps(mode), two to a line. Each is a quiet card
-- (look = "quiet"), like the pages in the side column: no box
-- until you point at it, and the highlight pill for the picked
-- one. Under them, a line says what the picked map is like.
--
-- Picking a new game mode fills the rows again and picks that
-- mode's own map (default_map in its mod.toml), or its first one.
-- ============================================================

local Layout = require("./layout")

export type MapList = {
    fill: (gameMode: GameModeDescriptor) -> (),
    chosen: () -> string?,
    onChosen: (callback: (mapId: string?) -> ()) -> (),
}

local function addRow(parent: UIParent, map: MapDescriptor): UICard
    local row = UI.card({
        parent = parent,
        look = "quiet",
        width = Layout.MAP_ROW_WIDTH,
        height = Layout.ROW_HEIGHT,
    })
    UI.label({ parent = row, text = map.name, verticalAlign = "center" })
    return row
end

local function build(parent: UIParent): MapList
    UI.label({ parent = parent, text = "Map", role = "caption" })
    local scroll = UI.scroll({
        parent = parent,
        height = Layout.MAPS_HEIGHT,
        width = Layout.RIGHT_WIDTH,
    })
    local list = UI.panel({
        parent = scroll,
        layout = "grid",
        columns = Layout.MAP_COLUMNS,
        gap = Layout.TINY_GAP,
    })
    local about =
        UI.label({ parent = parent, text = "", role = "small", width = Layout.RIGHT_WIDTH })
    local rows: { [string]: UICard } = {}
    local maps: { [string]: MapDescriptor } = {}
    local chosenMap: string? = nil
    local whenChosen: (mapId: string?) -> () = function() end

    local function choose(mapId: string?)
        chosenMap = mapId
        for id, row in rows do
            row.selected = id == mapId
        end
        local map = if mapId then maps[mapId] else nil
        about.text = if map then map.description else ""
        whenChosen(mapId)
    end

    local function fill(gameMode: GameModeDescriptor)
        list:destroyChildren()
        table.clear(rows)
        table.clear(maps)
        for _, map in Session.maps(gameMode.id) do
            local row = addRow(list, map)
            row.pressed:connect(function()
                choose(map.id)
            end)
            rows[map.id] = row
            maps[map.id] = map
        end
        choose(gameMode.defaultMap or gameMode.maps[1])
    end

    return {
        fill = fill,
        chosen = function()
            return chosenMap
        end,
        onChosen = function(callback)
            whenChosen = callback
        end,
    }
end

return table.freeze({ build = build })
