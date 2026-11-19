--!strict

-- ============================================================
-- Admin: the menu on your screen
-- ============================================================
-- Once the server says you have a rank, `admin` in the console
-- (the key under Escape) opens the admin menu, or a key you give
-- "Admin menu" in the settings window, and the scoreboard's
-- right-click menu gets Kick, Ban..., and Admin menu.
--
-- This side only shows things and asks. Opening the menu asks the
-- server what's on (Shared.Ask); each button asks it to do one
-- thing (Shared.Act); the server checks your rank, does it or
-- says why not, and sends what's changed. The line at the bottom
-- of the window shows the answer.
--
-- The pages are in client/modules/: players_page, bans_page,
-- ranks_page, reports_page, and server_page (which also makes the
-- Log page); admin_window makes the window they sit in, and
-- confirm_card the "Are you sure?" for big rank changes.
--
-- Everyone (admin or not) sees ranks on the scoreboard: each
-- player's public "admin:title" value becomes a tag after their
-- name, so it's always clear who the admins are (rank_tags).
--
-- The other client files are for everyone: spectating.luau (the
-- card while an admin watches), warnings.luau, votes.luau, and
-- reports.luau ("Report to admins" on the scoreboard).
-- ============================================================

local AdminWindow = require("./modules/admin_window")
local BansPage = require("./modules/bans_page")
local ConfirmCard = require("./modules/confirm_card")
local PlayersPage = require("./modules/players_page")
local RankTags = require("./modules/rank_tags")
local RanksPage = require("./modules/ranks_page")
local Reports = require("../shared/reports")
local ReportsPage = require("./modules/reports_page")
local ServerPage = require("./modules/server_page")
local Shared = require("../shared/admin")

local MENU_ACTION = "admin_menu"
local KEY_HELP = "B closes this  ·  Type /help in chat for the commands"

local rank = ""
local title = ""
local powers: { [string]: boolean } = {}
local hasKey = false

local view = AdminWindow.build()

local function ask(page: string)
    Net.send(Shared.Ask, { page = page })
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

local playersPage = PlayersPage.build(view.pages[1], view.pageWidth, view.pageHeight, askToAct)
local bansPage = BansPage.build(view.pages[2], view.pageWidth, view.pageHeight, function(key)
    Net.send(Shared.Unban, { key = key })
end)
local ranksPage = RanksPage.build(view.pages[3], view.pageWidth, view.pageHeight, function(accountId, rankName)
    askToSetRank(accountId, rankName, false)
end)
local reportsPage = ReportsPage.build(view.pages[4], view.pageWidth, view.pageHeight, {
    act = function(action: string, matchId: string)
        askToAct(action, matchId, "", "", 0)
    end,
    dealtWith = function(id: number)
        Net.send(Reports.DealtWith, { id = id })
    end,
})
local serverPages =
    ServerPage.build(view.pages[5], view.pages[6], view.pageWidth, view.pageHeight, askServer)
local confirmCard = ConfirmCard.build()

for index, button in view.pageButtons do
    button.pressed:connect(function()
        AdminWindow.showPage(view, index)
        ask(AdminWindow.PAGE_NAMES[index])
    end)
end

-- ============================================================
-- 1. Opening and closing
-- ============================================================

local function setOpen(isOpen: boolean)
    view.window.visible = isOpen and rank ~= ""
    Messages.post("base:hud_covered", { by = "admin", covered = view.window.visible })
    if view.window.visible then
        view.keys.text = if Accessibility.current().hints then KEY_HELP else ""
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
    local menuKey = Input.action(MENU_ACTION, { label = "Admin menu", category = "Communication" })
    menuKey.pressed:connect(toggle)
    Console.command("admin", { help = "admin: opens or closes the admin menu" }, toggle)
    view.window.backPressed:connect(function()
        setOpen(false)
    end)
end

-- ============================================================
-- 2. What the server tells us
-- ============================================================

local function showScoreboardItems()
    if powers.kick then
        Messages.post("scoreboard:add_action", { id = "admin_kick", label = "Kick" })
    else
        Messages.post("scoreboard:remove_action", { id = "admin_kick" })
    end
    if powers.ban then
        Messages.post("scoreboard:add_action", { id = "admin_ban", label = "Ban..." })
    else
        Messages.post("scoreboard:remove_action", { id = "admin_ban" })
    end
    local isStaff = rank ~= ""
    local topic = if isStaff then "scoreboard:add_action" else "scoreboard:remove_action"
    Messages.post(topic, { id = "admin_menu", label = "Admin menu..." })
end

Net.listen(Shared.YouAre, function(told)
    rank, title = told.rank, told.title
    table.clear(powers)
    for _, power in told.powers do
        powers[power] = true
    end
    view.rankLine.text = if rank ~= "" then `Your rank here: {title}` else ""
    showScoreboardItems()
    if rank ~= "" then
        addKey()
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
            accountId = list.accountIds[index] or "",
            state = list.states[index] or "",
            canAct = list.canAct[index] == true,
            warnings = list.warnings[index] or "",
        })
    end
    playersPage.show(rows, powers)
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
    ranksPage.show(rows)
end)

Net.listen(Reports.List, function(list)
    local rows: { ReportsPage.ReportRow } = {}
    for index, id in list.ids do
        table.insert(rows, {
            id = id,
            line = list.lines[index] or "",
            targetId = list.targetIds[index] or "",
            isDealtWith = list.isDealtWith[index] == true,
        })
    end
    reportsPage.show(rows, powers)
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
            ends = list.ends[index] or "",
            bannedBy = list.bannedBy[index] or "",
            note = list.notes[index] or "",
        })
    end
    bansPage.show(rows, powers.unban == true)
end)

Net.listen(Shared.ServerFacts, function(facts)
    playersPage.setRanks(facts.ranks)
    ranksPage.setRanks(facts.ranks)
    serverPages.show(facts, powers)
end)

Net.listen(Shared.Result, function(result)
    view.status.text = Players.shownText(result.text)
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
        setOpen(true)
        AdminWindow.showPage(view, 1)
        playersPage.pick(data.matchId)
    end
end)

RankTags.start()
