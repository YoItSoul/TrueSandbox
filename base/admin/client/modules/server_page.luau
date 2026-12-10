--!strict

-- ============================================================
-- Admin: the Server and Log pages
-- ============================================================
-- Server:
--   Change the map      [Sandbox]  [Training Yard]   Change map
--                       Restart this match
--   Message everyone    ................................  Send
--   admin.toml          any mistakes in it, in red
--
-- Log: the newest lines of the admin log, newest first. The full
-- log is a file in the server folder (logs/admin-<month>.txt), with
-- the details only staff see. Public log opens the log every player
-- reads (client/admin_log.luau), with Whose for the owner.
--
-- The lists of game modes and maps come from the server, since
-- the server may have mods this game doesn't. They start on what's
-- playing now. Changing the map and restarting need you on duty, so
-- off duty they're greyed out, saying so.
-- ============================================================

local PICK_WIDTH = 360
local BUTTON_WIDTH = 220

export type Facts = {
    gameModes: { string },
    gameModeNames: { string },
    mapsOf: { string },
    mapIds: { string },
    mapNames: { string },
    currentGameMode: string,
    currentMap: string,
    log: { string },
    problems: { string },
}

export type ServerAsk = (action: string, gameMode: string, map: string, text: string) -> ()

export type Pages = {
    show: (facts: Facts, powers: { [string]: boolean }) -> (),
    -- nil when this server doesn't use duty.
    setDuty: (onDuty: boolean?) -> (),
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
    UI.label({ parent = mapCard, text = Translations.text("Change the map"), role = "caption" })
    local mapRow = UI.panel({ parent = mapCard, layout = "row", gap = sizes.gapSmall })
    local modePick = UI.dropdown({ parent = mapRow, options = { "" }, width = PICK_WIDTH })
    local mapPick = UI.dropdown({ parent = mapRow, options = { "" }, width = PICK_WIDTH })
    local change = UI.button({ parent = mapRow, text = Translations.text("Change map"), width = BUTTON_WIDTH })
    local restartRow = UI.panel({ parent = mapCard, layout = "row" })
    local restart = UI.button({
        parent = restartRow,
        text = Translations.text("Restart this match"),
        width = PICK_WIDTH,
    })
    UI.label({
        parent = mapCard,
        text = Translations.text("Everyone moves to the new match. A match lasts at least 20 seconds."),
        role = "small",
    })

    local sayCard = UI.panel({
        parent = serverPage,
        box = "card",
        gap = sizes.gapSmall,
        width = width,
    })
    UI.label({ parent = sayCard, text = Translations.text("Message everyone"), role = "caption" })
    local sayRow = UI.panel({ parent = sayCard, layout = "row", gap = sizes.gapSmall })
    local message = UI.textField({
        parent = sayRow,
        placeholder = Translations.text("Shows in everyone's chat with your name"),
        width = 2 * PICK_WIDTH + sizes.gapSmall,
    })
    local send = UI.button({ parent = sayRow, text = Translations.text("Send"), width = BUTTON_WIDTH })

    local problemCard = UI.panel({
        parent = serverPage,
        box = "card",
        gap = sizes.gapSmall,
        width = width,
        visible = false,
    })
    UI.label({ parent = problemCard, text = Translations.text("Mistakes in admin.toml"), role = "caption" })
    local problemLines = UI.panel({ parent = problemCard, gap = sizes.gapSmall })

    local logTop = UI.panel({ parent = logPage, layout = "row", gap = sizes.gapSmall })
    UI.label({ parent = logTop, text = Translations.text("The admin log, newest first"), role = "caption" })
    UI.button({ parent = logTop, text = Translations.text("Public log"), style = "quiet" }).pressed:connect(function()
        Messages.post("admin:open_log", {})
    end)
    -- As tall as the other pages, with the row above and the page's
    -- gap, so the window doesn't move when this page opens.
    local logList = UI.scroll({
        parent = logPage,
        width = width,
        height = height - sizes.control - sizes.gapMedium,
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
        mapPick.options = if #names > 0 then names else { Translations.text("(no maps)") }
        mapPick.selected = table.find(mapIds, facts.currentMap) or 1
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
        local last = shown
        local isOtherMatch = last == nil or last.currentGameMode ~= facts.currentGameMode or last.currentMap ~= facts.currentMap
        shown = facts
        mapCard.visible = powers.map == true
        sayCard.visible = powers.announce == true
        if isOtherMatch then
            local names = facts.gameModeNames
            modePick.options = if #names > 0 then names else { Translations.text("(none)") }
            modePick.selected = table.find(facts.gameModes, facts.currentGameMode) or 1
            showMaps()
        end
        problemCard.visible = #facts.problems > 0
        problemLines:destroyChildren()
        fill(problemLines, facts.problems, colors.red)
        logList:destroyChildren()
        fill(logList, if #facts.log > 0 then facts.log else { Translations.text("Nothing yet, or your rank can't read the log.") }, nil)
    end

    local function setDuty(onDuty: boolean?)
        local why = if onDuty == false then Translations.text("Go on duty first, with the button at the top.") else nil
        for _, button in { change, restart } do
            button.enabled = why == nil
            button.tooltip = why
        end
    end

    return { show = show, setDuty = setDuty }
end

return table.freeze({ build = build })
