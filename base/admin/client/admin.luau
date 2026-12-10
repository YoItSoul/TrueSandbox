--!strict

-- ============================================================
-- Admin: the menu on your screen
-- ============================================================
-- Once the server says you have a rank, F3 (or the key you give
-- "Admin menu" in the settings window) or `admin` in the console
-- opens the admin menu, a toast says so the first time, and the
-- scoreboard's right-click menu gets Kick, Ban..., and Admin menu.
--
-- This side only shows things and asks. Opening the menu asks the
-- server what's on (Shared.Ask); each button asks it to do one
-- thing (Shared.Act); the server checks your rank, does it or
-- says why not, and sends what's changed. The line at the bottom
-- of the window shows the answer. The Players, Bans, and Ranks
-- lists come a page at a time: each ask says what that page's
-- search box holds, which page of the list, and who's picked.
--
-- The pages are in client/modules/: players_page, bans_page,
-- ranks_page (with rank_definitions, the rank editor), reports_page,
-- and server_page (which also makes the Log page); admin_window
-- makes the window they sit in, and confirm_card the "Are you sure?"
-- for big rank changes.
--
-- Everyone (admin or not) sees ranks on the scoreboard: each
-- player's public "admin:title" value becomes a tag after their
-- name, so it's always clear who the admins are, and public roles
-- (a VIP badge) get a tag of their own (rank_tags).
--
-- The other client files are for everyone: spectating.luau (the
-- card while an admin watches), warnings.luau, votes.luau, and
-- reports.luau ("Report to admins" on the scoreboard), and admin_log.luau
-- (the admin log every player reads, from the scoreboard or /adminlog).
-- ============================================================

local AdminWindow = require("./modules/admin_window")
local BansPage = require("./modules/bans_page")
local ConfirmCard = require("./modules/confirm_card")
local PlayersPage = require("./modules/players_page")
local RankDefinitions = require("./modules/rank_definitions")
local RankTags = require("./modules/rank_tags")
local RanksPage = require("./modules/ranks_page")
local Reports = require("../shared/reports")
local ReportsPage = require("./modules/reports_page")
local ServerPage = require("./modules/server_page")
local Shared = require("../shared/admin")
local Told = require("../shared/told")

local MENU_ACTION = "admin_menu"

local rank = ""
local title = ""
local powers: { [string]: boolean } = {}
local hasKey = false
local menuKey: InputAction? = nil
local isToldOfMenu = false

local view = AdminWindow.build()

type Browsing = { search: string, from: number }

-- What each list's search box holds, and which page of it shows.
local browsing: { [string]: Browsing } = {
    Players = { search = "", from = 1 },
    Bans = { search = "", from = 1 },
    Ranks = { search = "", from = 1 },
}
local pickedId = ""

local function ask(page: string)
    local seen = browsing[page]
    Net.send(Shared.Ask, {
        page = page,
        search = if seen then seen.search else "",
        from = if seen then seen.from else 1,
        picked = pickedId,
    })
end

local function browse(page: string): (search: string, from: number) -> ()
    return function(search: string, from: number)
        browsing[page] = { search = search, from = from }
        ask(page)
    end
end

local function askToAct(action: string, matchId: string, text: string, note: string, seconds: number)
    Net.send(Shared.Act, {
        action = action,
        matchId = matchId,
        text = text,
        note = note,
        seconds = seconds,
    })
end

local function askServer(action: string, gameMode: string, map: string, text: string)
    Net.send(Shared.ServerAct, { action = action, gameMode = gameMode, map = map, text = text })
end

local function askToSetRank(accountId: string, rankName: string, confirmed: boolean)
    Net.send(Shared.SetRank, { accountId = accountId, rank = rankName, confirmed = confirmed })
end

-- The last change asked of a rank, sent again with confirmed when
-- the server asks "Are you sure?".
local lastRankEdit: Shared.EditRankPayload? = nil

local function askToEditRank(action: string, rankName: string, rankTitle: string, level: number, rankPowers: { string }, banHours: number)
    local asked: Shared.EditRankPayload = {
        action = action,
        rank = rankName,
        title = rankTitle,
        level = level,
        powers = rankPowers,
        banHours = banHours,
        confirmed = false,
    }
    lastRankEdit = asked
    Net.send(Shared.EditRank, asked)
end

local playersPage = PlayersPage.build(view.pages[1], view.pageWidth, view.pageHeight, {
    act = askToAct,
    browse = browse("Players"),
    pick = function(matchId: string)
        pickedId = matchId
        if view.window.visible then
            ask("Players")
        end
    end,
})
local bansPage = BansPage.build(view.pages[2], view.pageWidth, view.pageHeight, {
    unban = function(key: string)
        Net.send(Shared.Unban, { key = key })
    end,
    browse = browse("Bans"),
})
local ranksPage = RanksPage.build(view.pages[3], view.pageWidth, view.pageHeight, {
    setRank = function(accountId: string, rankName: string)
        askToSetRank(accountId, rankName, false)
    end,
    editRank = askToEditRank,
    changeRole = function(role: string, seconds: number, giving: boolean)
        askToAct(if giving then "give_role" else "take_role", pickedId, role, "", seconds)
    end,
    browse = browse("Ranks"),
})
local reportsPage = ReportsPage.build(view.pages[4], view.pageWidth, view.pageHeight, {
    act = function(action: string, matchId: string)
        askToAct(action, matchId, "", "", 0)
    end,
    dealtWith = function(id: number)
        Net.send(Reports.DealtWith, { id = id })
    end,
    claim = function(id: number, wanted: boolean)
        Net.send(Reports.Claim, { id = id, claim = wanted })
    end,
    unban = function(key: string)
        Net.send(Shared.Unban, { key = key })
    end,
})
local serverPages =
    ServerPage.build(view.pages[5], view.pages[6], view.pageWidth, view.pageHeight, askServer)
local confirmCard = ConfirmCard.build()

-- On duty or off, as everyone's game sees it ("admin:on_duty":
-- true or false for staff while this server uses duty, nil when it
-- doesn't).
local ON_DUTY_VALUE = "admin:on_duty"

local function showDuty()
    local onDuty = if LocalPlayer:isValid() then LocalPlayer:getValue(ON_DUTY_VALUE) else nil
    view.dutyButton.visible = onDuty ~= nil
    view.dutyButton.text = if onDuty == true then Translations.text("Go off duty") else Translations.text("Go on duty")
    local isOn: boolean? = if onDuty == nil then nil else onDuty == true
    playersPage.setDuty(isOn)
    serverPages.setDuty(isOn)
end

view.dutyButton.pressed:connect(function()
    askServer("duty", "", "", "")
end)
-- Watching someone (the server sets SPECTATING_VALUE on you as you
-- start) closes the menu, so it doesn't sit over the view.
local SPECTATING_VALUE = "admin:spectating"
local setOpen: (isOpen: boolean) -> ()

local function onOwnValue(key: string)
    if key == ON_DUTY_VALUE then
        showDuty()
    elseif key == SPECTATING_VALUE and LocalPlayer:getValue(SPECTATING_VALUE) == true and view.window.visible then
        setOpen(false)
    end
end

Players.each(function(player: Player)
    if LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId then
        player.valueChanged:connect(onOwnValue)
        showDuty()
    end
end)

for index, button in view.pageButtons do
    button.pressed:connect(function()
        AdminWindow.showPage(view, index)
        ask(AdminWindow.PAGE_NAMES[index])
    end)
end

-- ============================================================
-- 1. Opening and closing
-- ============================================================

function setOpen(isOpen: boolean)
    if view.window.visible and not isOpen then
        Net.send(Shared.Closed, {})
    end
    view.window.visible = isOpen and rank ~= ""
    Messages.post("base:hud_covered", { by = "admin", covered = view.window.visible })
    if view.window.visible then
        showDuty()
        view.pageButtons[1]:focus()
        ask("Players")
    end
end

local function addKey()
    if hasKey then
        return
    end
    hasKey = true
    local function toggle()
        setOpen(not view.window.visible)
    end
    local key = Input.action(
        MENU_ACTION,
        { keys = { "F3" }, title = Translations.text("Admin menu"), category = "Communication" }
    )
    key.pressed:connect(toggle)
    menuKey = key
    Console.command("admin", { help = Translations.text("admin: opens or closes the admin menu") }, toggle)
    view.window.backPressed:connect(function()
        setOpen(false)
    end)
    -- Escape is the pause key too. While the menu is open, it closes
    -- the menu instead, and "base:escape_taken" tells Base's pause
    -- menu not to open with the same press.
    Input.action("pause").pressed:connect(function()
        if view.window.visible then
            Messages.post("base:escape_taken", { by = "admin" })
            setOpen(false)
        end
    end)
end

-- ============================================================
-- 2. What the server tells us
-- ============================================================

local function showScoreboardItems()
    if powers.kick then
        Messages.post("scoreboard:add_action", { id = "admin_kick", label = Translations.text("Kick") })
    else
        Messages.post("scoreboard:remove_action", { id = "admin_kick" })
    end
    if powers.ban then
        Messages.post("scoreboard:add_action", { id = "admin_ban", label = Translations.text("Ban...") })
    else
        Messages.post("scoreboard:remove_action", { id = "admin_ban" })
    end
    local isStaff = rank ~= ""
    local topic = if isStaff then "scoreboard:add_action" else "scoreboard:remove_action"
    Messages.post(topic, { id = "admin_menu", label = Translations.text("Admin menu...") })
end

-- The first time you have a rank, how to open the menu.
local function tellOfMenu()
    if isToldOfMenu then
        return
    end
    isToldOfMenu = true
    local keyText = if menuKey then menuKey.keyText else nil
    Toasts.show(if keyText
        then Translations.text("You're {title} here. Press {key} to open the admin menu.", { title = title, key = keyText })
        else Translations.text("You're {title} here. Type admin in the console to open the admin menu.", { title = title }))
end

Net.listen(Shared.YouAre, function(told)
    rank, title = told.rank, told.title
    table.clear(powers)
    for _, power in told.powers do
        powers[power] = true
    end
    view.rankLine.text = if rank ~= "" then Translations.text("Your rank here is {title}.", { title = title }) else ""
    showScoreboardItems()
    if rank ~= "" then
        addKey()
        tellOfMenu()
    elseif view.window.visible then
        setOpen(false)
    end
end)

Net.listen(Shared.PlayerList, function(list)
    local rows: { PlayersPage.PlayerRow } = {}
    for index, matchId in list.matchIds do
        table.insert(rows, {
            matchId = matchId,
            name = list.names[index] or "",
            title = list.titles[index] or "",
            state = list.states[index] or "",
        })
    end
    playersPage.show(rows, list.total, list.from)
end)

Net.listen(Shared.Picked, function(told)
    local row: PlayersPage.PickedRow? = if told.isHere
        then {
            matchId = told.matchId,
            name = told.name,
            title = told.title,
            state = told.state,
            accountId = told.accountId,
            canAct = told.canAct,
            warnings = told.warnings,
        }
        else nil
    if not told.isHere and told.matchId == pickedId then
        pickedId = ""
    end
    playersPage.showPicked(told.matchId, row, powers)
end)

Net.listen(Shared.RankList, function(list)
    local rows: { RanksPage.RankRow } = {}
    for index, accountId in list.accountIds do
        table.insert(rows, {
            accountId = accountId,
            name = list.names[index] or "",
            title = list.titles[index] or "",
            source = list.sources[index] or "",
            canChange = list.canChange[index] == true,
            isHere = list.isHere[index] == true,
        })
    end
    ranksPage.show(rows, list.total, list.from)
end)

Net.listen(Reports.List, function(list)
    local rows: { ReportsPage.ReportRow } = {}
    for index, id in list.ids do
        table.insert(rows, {
            id = id,
            line = list.lines[index] or "",
            targetId = list.targetIds[index] or "",
            isDealtWith = list.isDealtWith[index] == true,
            claim = list.claims[index] or "",
            details = list.details[index] or "",
            banKey = list.banKeys[index] or "",
        })
    end
    reportsPage.show(rows, powers)
end)

Net.listen(Shared.RankDefinitions, function(told: Shared.RankDefinitionsPayload)
    local definitions: { RankDefinitions.Definition } = {}
    for index, name in told.names do
        local rankPowers: { [string]: boolean } = {}
        local listed: string = told.powers[index] or ""
        for power in string.gmatch(listed, "[^,]+") do
            rankPowers[power] = true
        end
        table.insert(definitions, {
            name = name,
            title = told.titles[index] or "",
            level = told.levels[index] or 0,
            powers = rankPowers,
            banHours = told.banHours[index] or 0,
            source = told.sources[index] or "",
            canChange = told.canChange[index] == true,
            whyNot = told.whyNot[index] or "",
            holders = told.holders[index] or 0,
        })
    end
    local givable: { [string]: boolean } = {}
    for _, power in told.givable do
        givable[power] = true
    end
    ranksPage.showDefinitions({ definitions = definitions, givable = givable, highest = told.highest, undo = told.undo })
end)

Net.listen(Shared.RoleFacts, function(facts)
    ranksPage.showRoles(facts)
end)

Net.listen(Shared.ConfirmRankEdit, function(asked)
    confirmCard.ask(Players.shownText(asked.question), function()
        local last = lastRankEdit
        if last then
            local again = table.clone(last)
            again.confirmed = true
            Net.send(Shared.EditRank, again)
        end
    end)
end)

Net.listen(Shared.ConfirmRank, function(asked)
    confirmCard.ask(Players.shownText(asked.question), function()
        askToSetRank(asked.accountId, asked.rank, true)
    end)
end)

Net.listen(Shared.BanList, function(list)
    local rows: { BansPage.BanRow } = {}
    for index, key in list.keys do
        table.insert(rows, {
            key = key,
            name = list.names[index] or "",
            reason = list.reasons[index] or "",
            endsAt = list.endsAt[index] or 0,
            bannedBy = list.bannedBy[index] or "",
            note = list.notes[index] or "",
            appeal = list.appeals[index] or "",
        })
    end
    bansPage.show(rows, list.total, list.from, powers.unban == true)
end)

Net.listen(Shared.ServerFacts, function(facts)
    playersPage.setRanks(facts.ranks, facts.rankTitles)
    ranksPage.setRanks(facts.ranks, facts.rankTitles)
    serverPages.show(facts, powers)
end)

Net.listen(Shared.Result, function(result)
    view.status.text = Players.shownText(result.text)
end)

-- What the server says as a Told (shared/told.luau): looked up in
-- this mod's lang folder, in your language, then put in your chat
-- through Base's chat mod ("chat:show"). A command's answer shows on
-- the menu too, and an answer everyone was already told about
-- (Told.answer) only there.
Net.listen(Told.Said, function(said)
    local decoded: any = Json.decode(said.told)
    if type(decoded) ~= "table" or type(decoded.key) ~= "string" then
        return
    end
    local line = Told.text(decoded)
    local text = if said.silent then Translations.text("{line} (silent)", { line = line }) else line
    if decoded.chat ~= false then
        Messages.post("chat:show", { text = text })
    end
    if said.isResult then
        view.status.text = Players.shownText(text)
    end
end)

-- ============================================================
-- 3. The scoreboard
-- ============================================================

Messages.listen("scoreboard:action", function(data: any)
    if type(data) ~= "table" or type(data.matchId) ~= "string" then
        return
    end
    if data.id == "admin_kick" then
        askToAct("kick", data.matchId, "", "", 0)
    elseif data.id == "admin_ban" or data.id == "admin_menu" then
        playersPage.pick(data.matchId)
        setOpen(true)
        AdminWindow.showPage(view, 1)
    end
end)

RankTags.start()
