--!strict

-- ============================================================
-- Admin: the Server and Log pages
-- ============================================================
-- Server:
--   Change the map      [Sandbox]  [Training Yard]   Change map
--                       Restart this match
--   Message everyone    ................................  Send
--   Freedoms            [x] Everyone may fly through walls (noclip)
--                       [ ] Everyone may turn off damage (god)
--   admin.toml          any mistakes in it, in red
--
-- Log: the newest lines of the admin log, newest first. The full
-- log is a file in the server folder (logs/admin-<month>.txt).
--
-- The lists of game modes and maps come from the server, since
-- the server may have mods this game doesn't.
-- ============================================================

local PICK_WIDTH = 360
local BUTTON_WIDTH = 220

export type Facts = {
    gameModes: { string },
    gameModeNames: { string },
    mapsOf: { string },
    mapIds: { string },
    mapNames: { string },
    log: { string },
    problems: { string },
    freedomNames: { string },
    freedomTitles: { string },
    freedomWho: { string },
    freedomLocked: { string },
}

export type ServerAsk = (action: string, gameMode: string, map: string, text: string) -> ()

export type Pages = {
    show: (facts: Facts, powers: { [string]: boolean }) -> (),
}

local function mapsFor(facts: Facts, modeIndex: number): ({ string }, { string })
    local ids, names = {}, {}
    for id in string.gmatch(facts.mapsOf[modeIndex] or "", "[^,]+") do
        local found = table.find(facts.mapIds, id)
        table.insert(ids, id)
        table.insert(names, if found then facts.mapNames[found] else id)
    end
    return ids, names
end

local NO_LOG = "Nothing yet, or your rank can't read the log."

-- One tick box per freedom, the same line as the host's hosting
-- card: ticked lets everyone, unticked lets nobody. A server.toml
-- that says "staff" or a role shows that after the line. A game
-- mode's lock (a round in progress) greys it out and says why.
local function freedomLine(facts: Facts, index: number): string
    local name, who = facts.freedomNames[index], facts.freedomWho[index]
    local now = if who == "everyone" or who == "nobody"
        then ""
        elseif who == "staff" then ", now staff only"
        else `, now the {who} role only`
    local locked = facts.freedomLocked[index]
    local lockedText = if locked ~= "" then `. Off for now: {locked}` else ""
    return `Everyone may {facts.freedomTitles[index]} ({name}){now}{lockedText}`
end

local function showFreedoms(parent: UIPanel, facts: Facts, ask: ServerAsk)
    parent:destroyChildren()
    for index, name in facts.freedomNames do
        local tick = UI.checkbox({
            parent = parent,
            text = freedomLine(facts, index),
            checked = facts.freedomWho[index] == "everyone",
            enabled = facts.freedomLocked[index] == "",
        })
        tick.changed:connect(function(on: boolean)
            ask("freedom", "", name, if on then "everyone" else "nobody")
        end)
    end
end

local function build(
    serverPage: UIPanel,
    logPage: UIPanel,
    width: number,
    height: number,
    ask: ServerAsk
): Pages
    local sizes = UI.getTheme().sizes
    local colors = UI.getTheme().colors
    local mapCard = UI.panel({
        parent = serverPage,
        box = "card",
        gap = sizes.gapSmall,
        width = width,
    })
    UI.label({ parent = mapCard, text = "Change the map", role = "caption" })
    local mapRow = UI.panel({ parent = mapCard, layout = "row", gap = sizes.gapSmall })
    local modePick = UI.dropdown({ parent = mapRow, options = { "" }, width = PICK_WIDTH })
    local mapPick = UI.dropdown({ parent = mapRow, options = { "" }, width = PICK_WIDTH })
    local change = UI.button({ parent = mapRow, text = "Change map", width = BUTTON_WIDTH })
    local restartRow = UI.panel({ parent = mapCard, layout = "row" })
    local restart = UI.button({
        parent = restartRow,
        text = "Restart this match",
        width = PICK_WIDTH,
    })
    UI.label({
        parent = mapCard,
        text = "Everyone moves to the new match. A match lasts at least 20 seconds.",
        role = "small",
    })

    local sayCard = UI.panel({
        parent = serverPage,
        box = "card",
        gap = sizes.gapSmall,
        width = width,
    })
    UI.label({ parent = sayCard, text = "Message everyone", role = "caption" })
    local sayRow = UI.panel({ parent = sayCard, layout = "row", gap = sizes.gapSmall })
    local message = UI.textField({
        parent = sayRow,
        placeholder = "Shows in everyone's chat with your name",
        width = 2 * PICK_WIDTH + sizes.gapSmall,
    })
    local send = UI.button({ parent = sayRow, text = "Send", width = BUTTON_WIDTH })

    local freedomCard = UI.panel({
        parent = serverPage,
        box = "card",
        gap = sizes.gapSmall,
        width = width,
    })
    UI.label({ parent = freedomCard, text = "What everyone may do to themselves", role = "caption" })
    local freedomTicks = UI.panel({ parent = freedomCard, gap = sizes.gapSmall })
    UI.label({
        parent = freedomCard,
        text = "Using these isn't logged and needs no duty. Everyone sees a light mark over whoever does, unless server.toml says freedom_marks = false.",
        role = "small",
    })

    local problemCard = UI.panel({
        parent = serverPage,
        box = "card",
        gap = sizes.gapSmall,
        width = width,
        visible = false,
    })
    UI.label({ parent = problemCard, text = "Mistakes in admin.toml", role = "caption" })
    local problemLines = UI.panel({ parent = problemCard, gap = sizes.gapSmall })

    UI.label({ parent = logPage, text = "The admin log, newest first", role = "caption" })
    local logList = UI.scroll({
        parent = logPage,
        width = width,
        height = height - sizes.control,
        box = "inset",
        gap = sizes.gapTiny,
    })

    local shown: Facts? = nil
    local mapIds: { string } = {}

    local function showMaps()
        local facts = shown
        if not facts then
            return
        end
        local names
        mapIds, names = mapsFor(facts, modePick.selected)
        mapPick.options = if #names > 0 then names else { "(no maps)" }
        mapPick.selected = 1
    end

    modePick.changed:connect(showMaps)
    change.pressed:connect(function()
        local facts = shown
        if facts then
            ask("map", facts.gameModes[modePick.selected] or "", mapIds[mapPick.selected] or "", "")
        end
    end)
    restart.pressed:connect(function()
        ask("restart", "", "", "")
    end)
    local function sendMessage()
        if message.text ~= "" then
            ask("say", "", "", message.text)
            message.text = ""
        end
    end
    send.pressed:connect(sendMessage)
    message.submitted:connect(sendMessage)

    local function fill(parent: UIParent, lines: { string }, color: Color?)
        for _, line in lines do
            UI.label({
                parent = parent,
                text = line,
                role = "small",
                width = width - 2 * sizes.gapLarge,
                color = color,
            })
        end
    end

    local function show(facts: Facts, powers: { [string]: boolean })
        local isNew = shown == nil
        shown = facts
        mapCard.visible = powers.map == true
        sayCard.visible = powers.announce == true
        freedomCard.visible = powers.map == true
        showFreedoms(freedomTicks, facts, ask)
        if isNew then
            local names = facts.gameModeNames
            modePick.options = if #names > 0 then names else { "(none)" }
            modePick.selected = 1
            showMaps()
        end
        problemCard.visible = #facts.problems > 0
        problemLines:destroyChildren()
        fill(problemLines, facts.problems, colors.red)
        logList:destroyChildren()
        fill(logList, if #facts.log > 0 then facts.log else { NO_LOG }, nil)
    end

    return { show = show }
end

return table.freeze({ build = build })
