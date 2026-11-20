--!strict

-- ============================================================
-- Admin: the words for reports to admins
-- ============================================================
-- Two kinds of report, kept apart on purpose:
--   * "Report to admins" (this file) reaches this server's own
--     admins: someone griefing, cheating, or being a pain here.
--   * The game's report window (UI.report) goes to the True
--     Sandbox safety team, for things that are unsafe anywhere,
--     like a child at risk. No mod can change or replace it.
-- The card for the first always points to the second.
-- ============================================================

-- From a player: who they report (matchId, or "" for no one in
-- particular) and what happened.
local Send: EventDescriptor<{ matchId: string, text: string }> =
    Net.define("admin_report", { matchId = "string", text = "string" })

-- To admins as it arrives, and to the reporter: one line.
local Arrived: EventDescriptor<{ text: string }> = Net.define("admin_report_arrived", { text = "string" })

-- The recent reports, newest first, as lists that line up. ids
-- give back to mark one dealt with; targetIds are matchIds of those
-- still here ("" when they've left), for Watch and Go to.
-- An appeal from a banned player is on the list too: details says
-- what the ban was, and banKeys the account to give back to unban
-- them ("" for reports, and for bans by address).
local List: EventDescriptor<{
    ids: { number },
    lines: { string },
    targetIds: { string },
    isDealtWith: { boolean },
    details: { string },
    banKeys: { string },
}> = Net.define("admin_reports", {
    ids = "{number}",
    lines = "{string}",
    targetIds = "{string}",
    isDealtWith = "{boolean}",
    details = "{string}",
    banKeys = "{string}",
})

local DealtWith: EventDescriptor<{ id: number }> = Net.define("admin_report_dealt", { id = "number" })

return table.freeze({ Send = Send, Arrived = Arrived, List = List, DealtWith = DealtWith })
