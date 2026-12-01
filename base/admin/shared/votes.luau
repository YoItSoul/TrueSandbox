--!strict

-- ============================================================
-- Admin: the words for votes
-- ============================================================
-- When no admin is on, players can vote to kick someone or to
-- change the map. Only one vote runs at a time. Votes are secret:
-- everyone sees the totals, never who voted which way (the admin
-- log keeps that, for admins checking a vote was fair).
-- ============================================================

-- The vote running now, sent to everyone when it starts, each time
-- someone votes, and when it ends. question is "" when there's
-- none. endsAt is when it ends on the game's clock (Timers.now()),
-- which players' games read too, so they count down to it without
-- being told again; 0 once it's over. canVote and yourVote ("yes",
-- "no", or "") are about the player it's sent to. result is "" while
-- it runs, then the ending. question and result are Tolds as JSON
-- (shared/told.luau), which each player's game translates.
export type VoteState = {
    question: string,
    yes: number,
    no: number,
    needed: number,
    voters: number,
    endsAt: number,
    canVote: boolean,
    yourVote: string,
    result: string,
}

local State: NetDescriptor<VoteState> = Net.define("admin_vote", {
    question = "string",
    yes = "number",
    no = "number",
    needed = "number",
    voters = "number",
    endsAt = "number",
    canVote = "boolean",
    yourVote = "string",
    result = "string",
})

-- A vote from a player: "yes" or "no".
local Cast: NetDescriptor<{ choice: string }> = Net.define("admin_vote_cast", { choice = "string" })

-- Start a vote from the scoreboard: kind is "kick", with the
-- player's matchId and a reason word.
local Start: NetDescriptor<{ kind: string, matchId: string, reason: string }> =
    Net.define("admin_vote_start", { kind = "string", matchId = "string", reason = "string" })

-- The reasons a vote kick can give. They're ban reasons, since a
-- vote kick keeps the player out for a while.
local KICK_REASONS = table.freeze({ "Cheating", "Harassment", "Griefing", "Hate", "Other" })

return table.freeze({
    State = State,
    Cast = Cast,
    Start = Start,
    KICK_REASONS = KICK_REASONS,
})
