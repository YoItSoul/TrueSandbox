--!strict

-- ============================================================
-- Admin: the Bans page
-- ============================================================
-- Every ban on this server, one card each:
--
--   Bea                                                  Unban
--   Griefing · ends 2026-11-18 03:00 UTC · by Sam
--   Note: kept building walls round the spawn
--   Appeal, 2026-11-17 21:04 UTC: it wasn't me, it was my brother
--
-- A ban's appeal is what the banned player sent from their ban
-- screen; it's on the Reports page too.
--
-- Notes are private: only admins who can ban or unban get them,
-- and never the banned player. Each card's Unban button sends the
-- ban's key (an account id, or its place in the list for bans by
-- address, so no address ever reaches a player's game).
-- ============================================================

local UNBAN_WIDTH = 180

export type BanRow = {
    key: string,
    name: string,
    reason: string,
    ends: string,
    bannedBy: string,
    note: string,
    appeal: string,
}

export type Page = { show: (rows: { BanRow }, canUnban: boolean) -> () }

local function build(
    parent: UIPanel,
    width: number,
    height: number,
    unban: (key: string) -> ()
): Page
    local sizes = UI.getTheme().sizes
    local caption = UI.label({ parent = parent, text = "Bans", role = "caption" })
    local list = UI.scroll({
        parent = parent,
        width = width,
        height = height - sizes.control,
        gap = sizes.gapSmall,
    })
    local inside = width - 2 * (sizes.focusRing + sizes.focusGap) - sizes.gapMedium
    local textWidth = inside - UNBAN_WIDTH - 3 * sizes.gapLarge

    local function addCard(ban: BanRow, canUnban: boolean)
        local card = UI.panel({
            parent = list,
            box = "card",
            layout = "row",
            gap = sizes.gapLarge,
            width = inside,
        })
        local words = UI.panel({ parent = card, gap = 2, width = textWidth })
        UI.label({ parent = words, text = Players.shownText(ban.name) })
        local by = if ban.bannedBy ~= "" then ` · by {Players.shownText(ban.bannedBy)}` else ""
        UI.label({
            parent = words,
            text = `{ban.reason} · ends {ban.ends}{by}`,
            role = "small",
            width = textWidth,
        })
        if ban.note ~= "" then
            UI.label({
                parent = words,
                text = `Note: {ban.note}`,
                role = "small",
                width = textWidth,
            })
        end
        if ban.appeal ~= "" then
            UI.label({
                parent = words,
                text = `Appeal, {Players.shownText(ban.appeal)}`,
                role = "small",
                width = textWidth,
            })
        end
        local button = UI.button({
            parent = card,
            text = "Unban",
            width = UNBAN_WIDTH,
            enabled = canUnban,
        })
        button.pressed:connect(function()
            unban(ban.key)
        end)
    end

    local function show(rows: { BanRow }, canUnban: boolean)
        list:destroyChildren()
        caption.text = if #rows == 0 then "Nobody is banned." else `Bans ({#rows})`
        for _, ban in rows do
            addCard(ban, canUnban)
        end
    end

    return { show = show }
end

return table.freeze({ build = build })
