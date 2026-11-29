--!strict

-- ============================================================
-- Admin: the words for the public admin log
-- ============================================================
-- Every player can read what staff did on this server: who did
-- what to whom, when, and why. That page belongs to everyone, not
-- just to staff, so it has its own messages here, apart from the
-- admin menu's (shared/admin.luau).
--
-- The server decides what each player may read (admin.toml's
-- [accountability] public_log), and sends it a page at a time.
-- Nothing here lets anyone change a line: there is no message for
-- that, so no player's game, and no rank, can ask for it.
-- ============================================================

-- How many lines a page of the log holds.
local LINES_PER_PAGE = 12

-- From any player: the page from this line on (1, 13, 25, ...),
-- and whose actions only ("" for everyone's). Only the owner's
-- asks for one person are followed; everyone else gets the lot.
local Ask: EventDescriptor<{ from: number, staff: string }> =
    Net.define("admin_log_ask", { from = "number", staff = "string" })

-- From any player: the log's page is closed, so stop sending new
-- lines as they happen.
local Closed: EventDescriptor<{}> = Net.define("admin_log_closed", {})

-- One page, newest first. total is how many lines fit, from the
-- place of the first here. rules says, one line each, what this
-- server has turned off, so a server that hides its staff says so.
-- counts are the reports about each staff member this week, with
-- no reporter ever named. staff is who the owner can pick to see
-- alone (empty for everyone else), and picked whose lines these
-- are ("" for everyone's). why says why there's nothing to read,
-- when the server keeps the log from this player.
local Page: EventDescriptor<{
    lines: { string },
    total: number,
    from: number,
    rules: { string },
    counts: { string },
    staff: { string },
    picked: string,
    why: string,
}> = Net.define("admin_log_page", {
    lines = "{string}",
    total = "number",
    from = "number",
    rules = "{string}",
    counts = "{string}",
    staff = "{string}",
    picked = "string",
    why = "string",
})

-- A line the moment it's written, to everyone reading the log.
local Line: EventDescriptor<{ line: string }> = Net.define("admin_log_line", { line = "string" })

-- From the server: open the log's page (after /adminlog).
local Open: EventDescriptor<{}> = Net.define("admin_log_open", {})

return table.freeze({
    LINES_PER_PAGE = LINES_PER_PAGE,
    Ask = Ask,
    Closed = Closed,
    Page = Page,
    Line = Line,
    Open = Open,
})
