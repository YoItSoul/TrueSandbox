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
--   Bea
--   Moderator · key:81d0c4e2...
--   Their warnings: 2026-11-17 18:02 UTC, by Sam: spawn killing
--   Kick        Warn        Watch
--   Bring       Go to       Send back
--   ...         ...         ...
--   Kick and Warn show them this reason. For a ban it's a note...
--   Reason or note ..........................
--   [1 day]     [Griefing]  Ban
--   [Moderator] Set rank    Copy id
--
-- Every row lines up with the three columns of buttons. The reason
-- box is what Kick and Warn tell the player; for a ban, the player
-- reads only Why, and the box is a private note for staff. It empties
-- once one of those uses it. Watch spectates them: nobody sees you,
-- and only admins hear you, until you stop. Noclip and God switch
-- them for whoever's picked (pick yourself for your own); everyone
-- sees both. Those, Watch, the teleports, Freeze, Clean up, and Slay
-- need you on duty (Go on duty, at the top): off duty they're greyed
-- out, saying so, except for undoing (Unfreeze, or turning someone's
-- noclip or god off).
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
local MOST_WARNINGS_SHOWN = 4
local NO_RANK = "player"
-- What the reason box goes with: the actions that send it.
local USES_REASON: { [string]: boolean } = table.freeze({ kick = true, warn = true, ban = true } :: { [string]: boolean })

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
    setRanks: (ranks: { string }, titles: { string }) -> (),
    -- nil when this server doesn't use duty.
    setDuty: (onDuty: boolean?) -> (),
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

type Actions = {
    card: UIPanel,
    heading: UILabel,
    about: UILabel,
    warnings: UILabel,
    grid: UIPanel,
    reason: UITextField,
    banRow: UIPanel,
    lengthPick: UIDropdown,
    reasonPick: UIDropdown,
    ban: UIButton,
    rankRow: UIPanel,
    rankPick: UIDropdown,
    setRank: UIButton,
    copy: UIButton,
}

-- The card on the right. It sits in a column of its own, so it's as
-- tall as what's in it rather than the list beside it.
local function buildActions(parent: UIPanel, panelWidth: number): Actions
    local sizes = UI.getTheme().sizes
    local holder = UI.panel({ parent = parent, width = panelWidth })
    local card = UI.panel({ parent = holder, box = "card", gap = sizes.gapMedium, width = panelWidth })
    local inside = panelWidth - 2 * sizes.gapLarge
    local columns = BUTTON_COLUMNS * BUTTON_WIDTH + (BUTTON_COLUMNS - 1) * sizes.gapSmall
    local function threeAcross(): UIPanel
        return UI.panel({ parent = card, layout = "row", gap = sizes.gapSmall })
    end
    local function pickIn(row: UIPanel, options: { string }, selected: number, tooltip: string?): UIDropdown
        return UI.dropdown({ parent = row, options = options, selected = selected, width = BUTTON_WIDTH, tooltip = tooltip })
    end
    local function buttonIn(row: UIPanel, text: string, tooltip: string?): UIButton
        return UI.button({ parent = row, text = Translations.text(text), width = BUTTON_WIDTH, tooltip = tooltip })
    end
    local heading = UI.label({ parent = card, text = "", role = "heading" })
    local about = UI.label({ parent = card, text = "", role = "small", width = inside })
    local warnings = UI.label({ parent = card, text = "", role = "small", width = inside })
    local grid = UI.panel({ parent = card, layout = "grid", columns = BUTTON_COLUMNS, gap = sizes.gapSmall })
    local reasonWords = UI.panel({ parent = card, gap = sizes.gapTiny })
    UI.label({
        parent = reasonWords,
        text = Translations.text("Kick and Warn show them this reason. For a ban, it's a note only staff see."),
        role = "small",
        width = columns,
    })
    local reason = UI.textField({ parent = reasonWords, placeholder = Translations.text("Reason or note"), width = columns })
    local banRow = threeAcross()
    local lengthPick = pickIn(banRow, lengthLabels(), 2, Translations.text("How long, for a ban or a mute"))
    local reasonPick = pickIn(banRow, Shared.BAN_REASONS, 3, Translations.text("Why: the reason the banned player sees"))
    local ban = buttonIn(banRow, "Ban")
    local rankRow = threeAcross()
    local rankPick = pickIn(rankRow, { Translations.text("Player") }, 1)
    local setRank = buttonIn(rankRow, "Set rank")
    local copy = buttonIn(rankRow, "Copy id", Translations.text("For admin.toml"))
    return {
        card = card,
        heading = heading,
        about = about,
        warnings = warnings,
        grid = grid,
        reason = reason,
        banRow = banRow,
        lengthPick = lengthPick,
        reasonPick = reasonPick,
        ban = ban,
        rankRow = rankRow,
        rankPick = rankPick,
        setRank = setRank,
        copy = copy,
    }
end

-- Why a button is greyed out, or nil when it isn't: someone who
-- outranks you, or a power that waits for duty. Undoing never waits,
-- like the server's own check (actions.luau).
local function whyNot(entry: ActionButton, target: PickedRow, onDuty: boolean?): string?
    if not target.canAct then
        return Translations.text("Their rank is the same as yours or higher.")
    elseif onDuty ~= false or not table.find(Shared.DUTY_POWERS, entry.power) then
        return nil
    elseif entry.action == "unfreeze" then
        return nil
    end
    local them = Players.get(target.matchId)
    local isUndoing = them ~= nil
        and ((entry.action == "noclip" and them.noclip) or (entry.action == "god" and them.god))
    return if isUndoing then nil else Translations.text("Go on duty first, with the button at the top.")
end

local function build(parent: UIPanel, width: number, height: number, handlers: Handlers): Page
    local sizes = UI.getTheme().sizes
    -- The actions card needs its three columns of buttons and its
    -- padding; the list takes what's left.
    local columns = BUTTON_COLUMNS * BUTTON_WIDTH + (BUTTON_COLUMNS - 1) * sizes.gapSmall
    local cardNeeds = columns + 2 * sizes.gapSmall + 2 * sizes.gapLarge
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
    local actions = buildActions(row, width - listWidth - sizes.gapLarge)

    local picked: PickedRow? = nil
    local wantedId = ""
    local buttons: { ActionButton } = {}
    local cards: { Card } = {}
    local shownPowers: { [string]: boolean } = {}
    local onDuty: boolean? = nil
    local rankNames: { string } = { NO_RANK }
    -- What's typed in the reason box, from its changed event.
    local typedReason = ""
    actions.reason.changed:connect(function(text)
        typedReason = text
    end)

    local function lengthSeconds(): number
        local length = Shared.BAN_LENGTHS[actions.lengthPick.selected]
        return if length and length.seconds then length.seconds else 0
    end

    local function send(action: string, text: string)
        if not picked then
            return
        end
        handlers.act(action, picked.matchId, text, typedReason, lengthSeconds())
        if USES_REASON[action] then
            actions.reason.text = ""
            typedReason = ""
        end
    end

    for _, spec in BUTTONS do
        local button = UI.button({ parent = actions.grid, text = spec.label, width = BUTTON_WIDTH })
        button.pressed:connect(function()
            send(spec.action, typedReason)
        end)
        table.insert(buttons, { button = button, power = spec.power, action = spec.action })
    end
    actions.ban.pressed:connect(function()
        send("ban", Shared.BAN_REASONS[actions.reasonPick.selected])
    end)
    actions.setRank.pressed:connect(function()
        send("rank", rankNames[actions.rankPick.selected] or NO_RANK)
    end)
    actions.copy.pressed:connect(function()
        if picked and picked.accountId ~= "" then
            UI.copy(picked.accountId)
        end
    end)

    local function showActions()
        local target = picked
        actions.card.visible = target ~= nil
        if not target then
            return
        end
        actions.heading.text = Players.shownNameOf(target.matchId, target.name)
        local parts = { if target.title ~= "" then target.title else Translations.text("Player") }
        for _, part in { target.accountId, target.state } do
            if part ~= "" then
                table.insert(parts, part)
            end
        end
        actions.about.text = table.concat(parts, "  ·  ")
        actions.warnings.text = warningsText(target.warnings)
        for _, entry in buttons do
            local why = whyNot(entry, target, onDuty)
            entry.button.visible = shownPowers[entry.power] == true
            entry.button.enabled = why == nil
            entry.button.tooltip = why
        end
        actions.banRow.visible = shownPowers.ban == true
        actions.ban.enabled = target.canAct
        actions.rankRow.visible = true
        actions.rankPick.visible = shownPowers.ranks == true
        actions.setRank.visible = shownPowers.ranks == true
        actions.setRank.enabled = target.canAct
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
                local note = if player.title ~= "" then player.title else Translations.text("Player")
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

    -- The ranks you may give, shown by their titles. Every answer
    -- brings them, so the dropdown only changes when they do, and
    -- what's picked stays picked.
    local function setRanks(ranks: { string }, titles: { string })
        local names = { NO_RANK }
        local options = { Translations.text("Player") }
        for index, rank in ranks do
            table.insert(names, rank)
            table.insert(options, titles[index] or rank)
        end
        if table.concat(options, "\n") == table.concat(actions.rankPick.options, "\n") then
            return
        end
        local was = rankNames[actions.rankPick.selected]
        rankNames = names
        actions.rankPick.options = options
        actions.rankPick.selected = table.find(rankNames, was) or 1
    end

    local function setDuty(isOn: boolean?)
        onDuty = isOn
        showActions()
    end

    actions.card.visible = false
    return { show = show, showPicked = showPicked, setRanks = setRanks, setDuty = setDuty, pick = pick }
end

return table.freeze({ build = build })
