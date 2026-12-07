--!strict

-- ============================================================
-- Admin: the Players page
-- ============================================================
-- Everyone on the server down the left, as quiet cards (the one
-- you picked is the highlighted pill), ten at a time, with a search
-- box and Previous and Next over them (pager.luau). The cards are
-- made once and show each new page, so 500 players are as quick as
-- five. On the right, what you can do to the one you picked, sent by
-- the server on its own, so it stays while you look through other
-- pages:
--
--   Bea                               Moderator · key:81d0c4e2...
--   Warnings: 2026-11-17 18:02 UTC, by Sam: spawn killing
--   Kick   Warn   Watch   Bring   Go to   Send back  Freeze
--   Unfreeze   Mute chat   Mute voice   Unmute   Clean up
--   Noclip   God   Slay
--   Reason or note ........................................
--   How long [1 day]   Why [Griefing]   Ban
--   Rank [moderator]   Set rank         Copy id
--
-- Warn uses what's typed in the reason box. Watch spectates them:
-- nobody sees you, and only admins hear you, until you stop. Noclip
-- and God switch them for whoever's picked (pick yourself for your
-- own); everyone sees both. Those, Watch, the teleports, Freeze,
-- Clean up, and Slay need you on duty (Go on duty, at the top).
--
-- Only the buttons your rank's powers allow are shown, and they're
-- greyed out for someone who outranks you. The server checks all
-- of this again anyway: the page only makes it clear.
-- ============================================================

local Pager = require("./pager")
local Shared = require("../../shared/admin")

local LIST_WIDTH = 400 -- at most: narrower on a narrow page
local LEAST_LIST_WIDTH = 240
local BUTTON_WIDTH = 180
local BUTTON_COLUMNS = 3
local PICK_WIDTH = 210
local MOST_WARNINGS_SHOWN = 4

-- One card on the left.
export type PlayerRow = {
    matchId: string,
    name: string,
    title: string,
    state: string,
}

-- The one picked, on the right.
export type PickedRow = PlayerRow & {
    accountId: string,
    canAct: boolean,
    warnings: string,
}

export type Ask =
    (action: string, matchId: string, text: string, note: string, seconds: number) -> ()

export type Handlers = {
    act: Ask,
    browse: (search: string, from: number) -> (),
    pick: (matchId: string) -> (),
}

type ActionButton = { button: UIButton, power: string, action: string }
type Card = { card: UICard, name: UILabel, note: UILabel, matchId: string }

export type Page = {
    show: (rows: { PlayerRow }, total: number, from: number) -> (),
    showPicked: (matchId: string, row: PickedRow?, powers: { [string]: boolean }) -> (),
    setRanks: (ranks: { string }) -> (),
    pick: (matchId: string) -> (),
}

local BUTTONS = table.freeze({
    { label = Translations.text("Kick"), power = "kick", action = "kick" },
    { label = Translations.text("Warn"), power = "warn", action = "warn" },
    { label = Translations.text("Watch"), power = "spectate", action = "spectate" },
    { label = Translations.text("Bring"), power = "teleport", action = "bring" },
    { label = Translations.text("Go to"), power = "teleport", action = "goto" },
    { label = Translations.text("Send back"), power = "teleport", action = "return" },
    { label = Translations.text("Freeze"), power = "freeze", action = "freeze" },
    { label = Translations.text("Unfreeze"), power = "freeze", action = "unfreeze" },
    { label = Translations.text("Mute chat"), power = "mute", action = "mute_chat" },
    { label = Translations.text("Mute voice"), power = "mute", action = "mute_voice" },
    { label = Translations.text("Unmute"), power = "mute", action = "unmute" },
    { label = Translations.text("Clean up"), power = "cleanup", action = "cleanup" },
    { label = Translations.text("Noclip"), power = "noclip", action = "noclip" },
    { label = Translations.text("God"), power = "god", action = "god" },
    { label = Translations.text("Slay"), power = "slay", action = "slay" },
})

-- The newest few warnings, one per line.
local function warningsText(lines: string): string
    if lines == "" then
        return Translations.text("They have no warnings.")
    end
    local shown = {}
    for line in string.gmatch(lines, "[^\n]+") do
        if #shown < MOST_WARNINGS_SHOWN then
            table.insert(shown, line)
        end
    end
    return Translations.text("Their warnings:\n{lines}", { lines = table.concat(shown, "\n") })
end

local function lengthLabels(): { string }
    local labels = {}
    for _, length in Shared.BAN_LENGTHS do
        table.insert(labels, Translations.text(length.label))
    end
    return labels
end

local function build(parent: UIPanel, width: number, height: number, handlers: Handlers): Page
    local sizes = UI.getTheme().sizes
    -- The actions card needs its widest row (three buttons, or two
    -- picks and a button) and its padding; the list takes what's left.
    local widestRow = math.max(BUTTON_COLUMNS * BUTTON_WIDTH, 2 * PICK_WIDTH + BUTTON_WIDTH) + 2 * sizes.gapSmall
    local cardNeeds = widestRow + 2 * sizes.gapLarge
    local listWidth = math.clamp(width - cardNeeds - sizes.gapLarge, LEAST_LIST_WIDTH, LIST_WIDTH)
    local row = UI.panel({ parent = parent, layout = "row", gap = sizes.gapLarge })
    local left = UI.panel({ parent = row, gap = sizes.gapSmall, width = listWidth })
    local pager = Pager.build(left, listWidth, Shared.PLAYERS_PER_PAGE, handlers.browse)
    local list = UI.scroll({
        parent = left,
        width = listWidth,
        height = height - 2 * sizes.control - 2 * sizes.gapSmall,
        gap = sizes.gapTiny,
    })
    local nobody = UI.label({ parent = list, text = "", role = "small", visible = false })
    local panelWidth = width - listWidth - sizes.gapLarge
    local actions = UI.panel({
        parent = row,
        box = "card",
        gap = sizes.gapMedium,
        width = panelWidth,
    })
    local heading = UI.label({
        parent = actions,
        text = Translations.text("Pick someone on the left"),
        role = "heading",
    })
    local about = UI.label({
        parent = actions,
        text = "",
        role = "small",
        width = panelWidth - 2 * sizes.gapLarge,
    })
    local warningsLabel = UI.label({
        parent = actions,
        text = "",
        role = "small",
        width = panelWidth - 2 * sizes.gapLarge,
    })
    local grid = UI.panel({
        parent = actions,
        layout = "grid",
        columns = BUTTON_COLUMNS,
        gap = sizes.gapSmall,
    })
    local reasonField = UI.textField({
        parent = actions,
        placeholder = Translations.text("Reason or note (optional)"),
        width = panelWidth - 2 * sizes.gapLarge,
    })

    local banRow = UI.panel({ parent = actions, layout = "row", gap = sizes.gapSmall })
    local lengthPick = UI.dropdown({
        parent = banRow,
        options = lengthLabels(),
        selected = 2,
        width = PICK_WIDTH,
        tooltip = Translations.text("How long, for a ban or a mute"),
    })
    local reasonPick = UI.dropdown({
        parent = banRow,
        options = Shared.BAN_REASONS,
        selected = 3,
        width = PICK_WIDTH,
        tooltip = Translations.text("Why: the reason the banned player sees"),
    })
    local banButton = UI.button({ parent = banRow, text = Translations.text("Ban"), width = BUTTON_WIDTH })

    local rankRow = UI.panel({ parent = actions, layout = "row", gap = sizes.gapSmall })
    local rankPick = UI.dropdown({
        parent = rankRow,
        options = { "player" },
        selected = 1,
        width = PICK_WIDTH,
    })
    local rankButton = UI.button({ parent = rankRow, text = Translations.text("Set rank"), width = BUTTON_WIDTH })
    local copyButton = UI.button({
        parent = rankRow,
        text = Translations.text("Copy id"),
        width = BUTTON_WIDTH,
        tooltip = Translations.text("For admin.toml"),
    })

    local picked: PickedRow? = nil
    local wantedId = ""
    local buttons: { ActionButton } = {}
    local cards: { Card } = {}
    local shownPowers: { [string]: boolean } = {}

    local function lengthSeconds(): number
        local length = Shared.BAN_LENGTHS[lengthPick.selected]
        return if length and length.seconds then length.seconds else 0
    end

    local function send(action: string, text: string)
        if picked then
            handlers.act(action, picked.matchId, text, reasonField.text, lengthSeconds())
        end
    end

    for _, spec in BUTTONS do
        local button = UI.button({ parent = grid, text = spec.label, width = BUTTON_WIDTH })
        button.pressed:connect(function()
            send(spec.action, reasonField.text)
        end)
        table.insert(buttons, { button = button, power = spec.power, action = spec.action })
    end
    banButton.pressed:connect(function()
        send("ban", Shared.BAN_REASONS[reasonPick.selected])
    end)
    rankButton.pressed:connect(function()
        send("rank", rankPick.options[rankPick.selected] or "player")
    end)
    copyButton.pressed:connect(function()
        if picked and picked.accountId ~= "" then
            UI.copy(picked.accountId)
        end
    end)

    local function showActions()
        local target = picked
        actions.visible = target ~= nil
        if not target then
            return
        end
        heading.text = Players.shownNameOf(target.matchId, target.name)
        local parts = { if target.title ~= "" then target.title else "Player" }
        for _, part in { target.accountId, target.state } do
            if part ~= "" then
                table.insert(parts, part)
            end
        end
        about.text = table.concat(parts, "  ·  ")
        warningsLabel.text = warningsText(target.warnings)
        for _, entry in buttons do
            entry.button.visible = shownPowers[entry.power] == true
            entry.button.enabled = target.canAct
        end
        banRow.visible = shownPowers.ban == true
        banButton.enabled = target.canAct
        rankRow.visible = true
        rankPick.visible = shownPowers.ranks == true
        rankButton.visible = shownPowers.ranks == true
        rankButton.enabled = target.canAct
    end

    local function markPicked()
        for _, each in cards do
            each.card.selected = each.matchId ~= "" and each.matchId == wantedId
        end
    end

    -- Picks someone by matchId. The server sends who they are
    -- (showPicked), wherever they are in the list.
    local function pick(matchId: string)
        wantedId = matchId
        if not picked or picked.matchId ~= matchId then
            picked = nil
            showActions()
        end
        markPicked()
        handlers.pick(matchId)
    end

    local cardWidth = listWidth - 2 * (sizes.focusRing + sizes.focusGap) - sizes.gapMedium
    for _ = 1, Shared.PLAYERS_PER_PAGE do
        local card = UI.card({ parent = list, style = "quiet", width = cardWidth, gap = 2, visible = false })
        local each: Card = {
            card = card,
            name = UI.label({ parent = card, text = "" }),
            note = UI.label({ parent = card, text = "", role = "small" }),
            matchId = "",
        }
        card.pressed:connect(function()
            if each.matchId ~= "" then
                pick(each.matchId)
            end
        end)
        table.insert(cards, each)
    end

    local function show(rows: { PlayerRow }, total: number, from: number)
        for index, each in cards do
            local player = rows[index]
            each.card.visible = player ~= nil
            each.matchId = if player then player.matchId else ""
            if player then
                each.name.text = Players.shownNameOf(player.matchId, player.name)
                local note = if player.title ~= "" then player.title else "Player"
                each.note.text = if player.state ~= "" then `{note} · {player.state}` else note
            end
        end
        local search = pager.searchText()
        nobody.visible = total == 0
        nobody.text = if search ~= "" then Translations.text('Nobody here has "{search}" in their name.', { search = search }) else Translations.text("Nobody is here.")
        pager.show(from, #rows, total)
        markPicked()
    end

    -- What the server says about the one picked (`matchId`): nil once
    -- they've left. An answer about someone picked before is let go.
    local function showPicked(matchId: string, row: PickedRow?, powers: { [string]: boolean })
        shownPowers = powers
        if matchId ~= wantedId then
            return
        end
        picked = row
        if not row then
            wantedId = ""
            markPicked()
        end
        showActions()
    end

    local function setRanks(ranks: { string })
        local options = { "player" }
        for _, rank in ranks do
            table.insert(options, rank)
        end
        rankPick.options = options
        rankPick.selected = 1
    end

    actions.visible = false
    return { show = show, showPicked = showPicked, setRanks = setRanks, pick = pick }
end

return table.freeze({ build = build })
