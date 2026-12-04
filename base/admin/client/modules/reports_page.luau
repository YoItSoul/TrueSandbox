--!strict

-- ============================================================
-- Admin: the Reports page
-- ============================================================
-- What players sent with "Report to admins" (or /report), newest
-- first, the last 50:
--
--   2026-11-17 18:02 UTC, Cy about Bea: walls round the spawn
--                                 Watch   Go to   Dealt with
--
-- Watch and Go to only show while the reported player is still
-- here. Claim puts your name on it while you look into it ("Bea is
-- handling this"), and Let go takes it off. Dealt with puts your name
-- on it for good, so other admins know.
--
-- Appeals from banned players are here too, with what the ban was
-- under them, and Unban for admins who can lift bans:
--
--   2026-11-19 21:04 UTC, appeal from Dan: it was my brother
--   Banned on 2026-11-16 by Sam for Griefing, ends never
--                                         Unban   Dealt with
-- The game's own reports (UI.report) never come here: they go to the True
-- Sandbox safety team.
-- ============================================================

local BUTTON_WIDTH = 180

export type ReportRow = {
    id: number,
    line: string,
    targetId: string,
    isDealtWith: boolean,
    -- "" for nobody, "you", or "other".
    claim: string,
    details: string,
    banKey: string,
}

export type Handlers = {
    act: (action: string, matchId: string) -> (),
    dealtWith: (id: number) -> (),
    claim: (id: number, wanted: boolean) -> (),
    unban: (key: string) -> (),
}

export type Page = { show: (rows: { ReportRow }, powers: { [string]: boolean }) -> () }

local function build(parent: UIPanel, width: number, height: number, handlers: Handlers): Page
    local sizes = UI.getTheme().sizes
    local caption = UI.label({ parent = parent, text = "Reports", role = "caption" })
    local list = UI.scroll({
        parent = parent,
        width = width,
        height = height - sizes.control,
        gap = sizes.gapSmall,
    })
    local inside = width - 2 * (sizes.focusRing + sizes.focusGap) - sizes.gapMedium

    local function addButton(row: UIPanel, text: string, onPress: () -> ())
        local button = UI.button({ parent = row, text = text, width = BUTTON_WIDTH })
        button.pressed:connect(onPress)
    end

    local function addCard(report: ReportRow, powers: { [string]: boolean })
        local card = UI.panel({ parent = list, box = "card", gap = sizes.gapSmall, width = inside })
        UI.label({ parent = card, text = Players.shownText(report.line), role = "small", width = inside - 2 * sizes.gapLarge })
        if report.details ~= "" then
            UI.label({ parent = card, text = Players.shownText(report.details), role = "caption", width = inside - 2 * sizes.gapLarge })
        end
        local buttons = UI.panel({ parent = card, layout = "row", gap = sizes.gapSmall })
        if report.targetId ~= "" and powers.spectate then
            addButton(buttons, Translations.text("Watch"), function()
                handlers.act("spectate", report.targetId)
            end)
        end
        if report.targetId ~= "" and powers.teleport then
            addButton(buttons, Translations.text("Go to"), function()
                handlers.act("goto", report.targetId)
            end)
        end
        if report.banKey ~= "" and powers.unban then
            addButton(buttons, Translations.text("Unban"), function()
                handlers.unban(report.banKey)
            end)
        end
        if not report.isDealtWith and report.claim == "" then
            addButton(buttons, Translations.text("Claim"), function()
                handlers.claim(report.id, true)
            end)
        elseif not report.isDealtWith and report.claim == "you" then
            addButton(buttons, Translations.text("Let go"), function()
                handlers.claim(report.id, false)
            end)
        end
        if not report.isDealtWith then
            addButton(buttons, Translations.text("Dealt with"), function()
                handlers.dealtWith(report.id)
            end)
        end
    end

    local function show(rows: { ReportRow }, powers: { [string]: boolean })
        list:destroyChildren()
        local waiting = 0
        for _, report in rows do
            waiting += if report.isDealtWith then 0 else 1
            addCard(report, powers)
        end
        caption.text = if #rows == 0
            then Translations.text("No reports yet.")
            else Translations.text("Reports ({waiting} waiting)", { waiting = waiting })
    end

    return { show = show }
end

return table.freeze({ build = build })
