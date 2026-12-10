--!strict

-- ============================================================
-- The spawn menu: History
-- ============================================================
-- Under the tools, your newest steps, newest first, each with how
-- long ago it was:
--
--   HISTORY                         12/150  [Z]
--   Weld    Wooden crate + Beam 1 m        4s
--   Spawn   Wooden crate                  12s
--
-- The action comes from the entry (UndoEntry.action: "Spawn" for a
-- spawn, a tool's name for what it made); an entry a mod added
-- without one shows its text alone.
--
-- Z undoes the newest; click a step to undo it and everything after
-- it. The menu sends only "undo", or the step's id: the server
-- checks it's one of your own newest steps and undoes them one by
-- one, newest first (server/undo.luau), so the client can never pick
-- someone else's things. Your game is told your newest 10 steps
-- (Undo.entriesOf).
--
-- In Sandbox the heading also says how many things you have out and
-- how many you may: "12/150". The count is a value Sandbox's server
-- keeps for your game alone ("sandbox:propsOut"), and the most is
-- your limit, "sandbox:props" (LocalPlayer:limit). It's left out in
-- a game mode without that limit, or with no real one.
-- ============================================================

local Layout = require("./layout")
local Shared = require("../../shared/undo")

local REFRESH_SECONDS = 0.5
local AGO_WIDTH = 48
local ACTION_WIDTH = 70
local KEY_WIDTH = 56 -- room for the Z key cap
local OUT_KEY = "sandbox:propsOut"
local PROPS_LIMIT = "sandbox:props"
-- A limit this high is a host saying "no limit".
local NO_LIMIT = 1e9

-- "4s", "2m", "3h", "5d".
local function ago(seconds: number): string
    if seconds < 60 then
        return `{math.floor(seconds)}s`
    elseif seconds < 3600 then
        return `{math.floor(seconds / 60)}m`
    elseif seconds < 86400 then
        return `{math.floor(seconds / 3600)}h`
    end
    return `{math.floor(seconds / 86400)}d`
end

-- "12/150", or "" when there's nothing to say.
local function propsOut(): string
    local count = LocalPlayer:getValue(OUT_KEY)
    if type(count) ~= "number" then
        return ""
    end
    local found, most = pcall(function()
        return LocalPlayer:limit(PROPS_LIMIT)
    end)
    return if found and most < NO_LIMIT then `{count}/{most}` else ""
end

type Row = { card: UICard, action: UILabel, what: UILabel, ago: UILabel }

local function whatWidth(): number
    return Layout.TOOLS_WIDTH - 2 * Layout.CARD_EDGE - ACTION_WIDTH - AGO_WIDTH
end

local function newRow(parent: UIParent, index: number, ids: { number? }): Row
    local card = UI.card({
        parent = parent,
        layout = "row",
        gap = 0,
        style = "marked",
        width = Layout.TOOLS_WIDTH,
        height = Layout.HISTORY_ROW,
        visible = false,
    })
    card.pressed:connect(function()
        local id = ids[index]
        if id then
            Net.send(Shared.UndoTo, { id = id })
        end
    end)
    return {
        card = card,
        action = UI.label({ parent = card, text = "", verticalAlign = "center", width = ACTION_WIDTH, height = Layout.HISTORY_ROW }),
        what = UI.label({ parent = card, text = "", role = "small", verticalAlign = "center", width = whatWidth(), height = Layout.HISTORY_ROW }),
        ago = UI.label({ parent = card, text = "", role = "number", align = "end", verticalAlign = "center", width = AGO_WIDTH, height = Layout.HISTORY_ROW }),
    }
end

-- Gives back what the menu calls as it opens and closes: the list's
-- "ago" times tick on only while it's open.
local function build(parent: UIParent, isOpen: () -> boolean): (isShown: boolean) -> ()
    local undo = Input.action("undo", {
        keys = { "Z" },
        title = "Undo what you made",
        category = "Building",
    })
    undo.pressed:connect(function()
        Net.send(Shared.Undo, {})
    end)

    local top = UI.panel({ parent = parent, layout = "row", box = "panel", gap = 0, height = Layout.HEADING_ROW })
    local title = UI.label({
        parent = top,
        text = "History",
        role = "label",
        verticalAlign = "center",
        width = Layout.TOOLS_WIDTH - AGO_WIDTH * 2 - KEY_WIDTH - Layout.GAP,
        height = Layout.HEADING_ROW,
    })
    local out = UI.label({
        parent = top,
        text = "",
        role = "number",
        align = "end",
        verticalAlign = "center",
        width = AGO_WIDTH * 2,
        height = Layout.HEADING_ROW,
    })
    UI.keyIcon({ parent = top, action = "undo" })

    local ids: { number? } = {}
    local rows: { Row } = {}
    -- As many rows as the tallest screen gives room for; a shorter
    -- one shows fewer.
    for index = 1, Layout.HISTORY_MOST do
        table.insert(rows, newRow(parent, index, ids))
    end
    Layout.onRefresh(function()
        title.width = Layout.TOOLS_WIDTH - AGO_WIDTH * 2 - KEY_WIDTH - Layout.GAP
        for _, row in rows do
            row.card.width = Layout.TOOLS_WIDTH
            row.what.width = whatWidth()
        end
    end)

    local function show()
        if not isOpen() or not LocalPlayer:isValid() then
            return
        end
        out.text = propsOut()
        local entries = Undo.entriesOf(LocalPlayer)
        local now = Timers.now()
        for index, row in rows do
            local entry = if index <= Layout.HISTORY_ROWS then entries[index] else nil
            row.card.visible = entry ~= nil
            ids[index] = if entry then entry.id else nil
            if entry then
                local sizes = UI.getTheme().sizes
                row.action.text = UI.fit(entry.action or "", ACTION_WIDTH, { textSize = sizes.bodyText })
                row.action.visible = entry.action ~= nil
                row.what.text = UI.fit(entry.text, row.what.width, { textSize = sizes.smallText })
                row.ago.text = ago(now - entry.addedAt)
            end
        end
    end

    show()
    local refreshTimer: Connection? = nil
    return function(isShown: boolean)
        if isShown and not refreshTimer then
            show()
            refreshTimer = Timers.every(REFRESH_SECONDS, show)
        elseif not isShown and refreshTimer then
            refreshTimer:disconnect()
            refreshTimer = nil
        end
    end
end

return table.freeze({ build = build })
