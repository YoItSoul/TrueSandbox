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
local Send: NetDescriptor<{ matchId: string, text: string }> =
    Net.define("admin_report", { matchId = "string", text = "string" })

-- To admins as it arrives, and to the reporter: one line.
local Arrived: NetDescriptor<{ text: string }> = Net.define("admin_report_arrived", { text = "string" })

-- The recent reports, newest first, as lists that line up. ids
-- give back to mark one dealt with; targetIds are matchIds of those
-- still here ("" when they've left), for Watch and Go to. claims
-- says who's handling each: "" for nobody, "you", or "other".
-- An appeal from a banned player is on the list too: details says
-- what the ban was, and banKeys the account to give back to unban
-- them ("" for reports, and for bans by address).
local List: NetDescriptor<{
    ids: { number },
    lines: { string },
    targetIds: { string },
    isDealtWith: { boolean },
    claims: { string },
    details: { string },
    banKeys: { string },
}> = Net.define("admin_reports", {
    ids = "{number}",
    lines = "{string}",
    targetIds = "{string}",
    isDealtWith = "{boolean}",
    claims = "{string}",
    details = "{string}",
    banKeys = "{string}",
})

local DealtWith: NetDescriptor<{ id: number }> = Net.define("admin_report_dealt", { id = "number" })

-- Taking a report on (claim = true), so other staff see you're on it,
-- or letting it go again.
local Claim: NetDescriptor<{ id: number, claim: boolean }> =
    Net.define("admin_report_claim", { id = "number", claim = "boolean" })

return table.freeze({ Send = Send, Arrived = Arrived, List = List, DealtWith = DealtWith, Claim = Claim })
