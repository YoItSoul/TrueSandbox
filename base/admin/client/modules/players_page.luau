--!strict

-- ============================================================
-- Admin: the Players page
-- ============================================================
-- Everyone on the server down the left, as quiet cards (the one
-- you picked is the highlighted pill). On the right, what you can
-- do to the one you picked:
--
--   Bea                               Moderator · key:81d0c4e2...
--   Warnings: 2026-11-17 18:02 UTC, by Sam: spawn killing
--   Kick   Warn   Watch   Bring   Go to   Send back  Freeze
--   Unfreeze   Mute chat   Mute voice   Unmute   Clean up
--   Reason or note ........................................
--   How long [1 day]   Why [Griefing]   Ban
--   Rank [moderator]   Set rank         Copy id
--
-- Warn uses what's typed in the reason box. Watch spectates them:
-- nobody sees you, and only admins hear you, until you stop.
--
-- Only the buttons your rank's powers allow are shown, and they're
-- greyed out for someone who outranks you. The server checks all
-- of this again anyway: the page only makes it clear.
-- ============================================================

local Shared = require("../../shared/admin")

local LIST_WIDTH = 400
local BUTTON_WIDTH = 180
local BUTTON_COLUMNS = 3
local PICK_WIDTH = 210
local MOST_WARNINGS_SHOWN = 4

export type PlayerRow = {
    matchId: string,
    name: string,
    title: string,
    accountId: string,
    state: string,
    canAct: boolean,
    warnings: string,
}

export type Ask =
    (action: string, matchId: string, text: string, note: string, seconds: number) -> ()

type ActionButton = { button: UIButton, power: string, action: string }

export type Page = {
    show: (rows: { PlayerRow }, powers: { [string]: boolean }) -> (),
    setRanks: (ranks: { string }) -> (),
    pick: (matchId: string) -> (),
}

local BUTTONS = table.freeze({
    { label = "Kick", power = "kick", action = "kick" },
    { label = "Warn", power = "warn", action = "warn" },
    { label = "Watch", power = "spectate", action = "spectate" },
    { label = "Bring", power = "teleport", action = "bring" },
    { label = "Go to", power = "teleport", action = "goto" },
    { label = "Send back", power = "teleport", action = "return" },
    { label = "Freeze", power = "freeze", action = "freeze" },
    { label = "Unfreeze", power = "freeze", action = "unfreeze" },
    { label = "Mute chat", power = "mute", action = "mute_chat" },
    { label = "Mute voice", power = "mute", action = "mute_voice" },
    { label = "Unmute", power = "mute", action = "unmute" },
    { label = "Clean up", power = "cleanup", action = "cleanup" },
})

-- The newest few warnings, one per line.
local function warningsText(lines: string): string
    if lines == "" then
        return "No warnings."
    end
    local shown = {}
    for line in string.gmatch(lines, "[^\n]+") do
        if #shown < MOST_WARNINGS_SHOWN then
            table.insert(shown, line)
        end
    end
    return "Warnings:\n" .. table.concat(shown, "\n")
end

local function lengthLabels(): { string }
    local labels = {}
    for _, length in Shared.BAN_LENGTHS do
        table.insert(labels, length.label)
    end
    return labels
end

local function build(parent: UIPanel, width: number, height: number, ask: Ask): Page
    local sizes = UI.getTheme().sizes
    local row = UI.panel({ parent = parent, layout = "row", gap = sizes.gapLarge })
    local list = UI.scroll({
        parent = row,
        width = LIST_WIDTH,
        height = height,
        gap = sizes.gapTiny,
    })
    local panelWidth = width - LIST_WIDTH - sizes.gapLarge
    local actions = UI.panel({
        parent = row,
        box = "card",
        gap = sizes.gapMedium,
        width = panelWidth,
    })
    local heading = UI.label({
        parent = actions,
        text = "Pick someone on the left",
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
        placeholder = "Reason or note (optional)",
        width = panelWidth - 2 * sizes.gapLarge,
    })

    local banRow = UI.panel({ parent = actions, layout = "row", gap = sizes.gapSmall })
    local lengthPick = UI.dropdown({
        parent = banRow,
        options = lengthLabels(),
        selected = 2,
        width = PICK_WIDTH,
        tooltip = "How long, for a ban or a mute",
    })
    local reasonPick = UI.dropdown({
        parent = banRow,
        options = Shared.BAN_REASONS,
        selected = 3,
        width = PICK_WIDTH,
        tooltip = "Why: the reason the banned player sees",
    })
    local banButton = UI.button({ parent = banRow, text = "Ban", width = BUTTON_WIDTH })

    local rankRow = UI.panel({ parent = actions, layout = "row", gap = sizes.gapSmall })
    local rankPick = UI.dropdown({
        parent = rankRow,
        options = { "player" },
        selected = 1,
        width = PICK_WIDTH,
    })
    local rankButton = UI.button({ parent = rankRow, text = "Set rank", width = BUTTON_WIDTH })
    local copyButton = UI.button({
        parent = rankRow,
        text = "Copy id",
        width = BUTTON_WIDTH,
        tooltip = "For admin.toml",
    })

    local picked: PlayerRow? = nil
    local wantedId = ""
    local buttons: { ActionButton } = {}
    local shownRows: { PlayerRow } = {}
    local shownPowers: { [string]: boolean } = {}

    local function lengthSeconds(): number
        local length = Shared.BAN_LENGTHS[lengthPick.selected]
        return if length and length.seconds then length.seconds else 0
    end

    local function send(action: string, text: string)
        if picked then
            ask(action, picked.matchId, text, reasonField.text, lengthSeconds())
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

    local pick: (matchId: string) -> ()

    local function rebuildList()
        list:destroyChildren()
        local pickedId = if picked then picked.matchId else ""
        local cardWidth = LIST_WIDTH - 2 * (sizes.focusRing + sizes.focusGap) - sizes.gapMedium
        for _, player in shownRows do
            local card = UI.card({
                parent = list,
                look = "quiet",
                selected = pickedId == player.matchId,
                width = cardWidth,
                gap = 2,
            })
            UI.label({ parent = card, text = Players.shownNameOf(player.matchId, player.name) })
            local note = if player.title ~= "" then player.title else "Player"
            UI.label({
                parent = card,
                text = if player.state ~= "" then `{note} · {player.state}` else note,
                role = "small",
            })
            card.pressed:connect(function()
                pick(player.matchId)
            end)
        end
    end

    -- Picks someone by matchId. The list may not have arrived yet
    -- (the scoreboard opens the menu on a player), so the wish is
    -- kept until it does.
    function pick(matchId: string)
        wantedId = matchId
        picked = nil
        for _, player in shownRows do
            if player.matchId == matchId then
                picked = player
            end
        end
        rebuildList()
        showActions()
    end

    local function show(rows: { PlayerRow }, powers: { [string]: boolean })
        shownRows = rows
        shownPowers = powers
        pick(wantedId)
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
    return { show = show, setRanks = setRanks, pick = pick }
end

return table.freeze({ build = build })
