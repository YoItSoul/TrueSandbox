--!strict

-- ============================================================
-- Traitor: what both sides share
-- ============================================================
-- The server runs the rounds and tells each player what they may
-- know: the round's phase for everyone, a player's own role only to
-- them, who the other traitors are only to the traitors, and the
-- round's story to everyone once it's over.

-- The phase of the round, when it ends on the game's clock (Timers.now(),
-- which players' games read too; 0 for a phase that waits on something,
-- like enough players), a line to show, and which round this is since
-- the match started (0 before the first).
local Round: EventDescriptor<{ phase: string, endsAt: number, note: string, round: number }> =
    Net.define("traitor_round", {
        phase = "string",
        endsAt = "number",
        note = "string",
        round = "number",
    })

-- To each traitor: every living traitor this round, by matchId, with
-- their names in the same order.
local Allies: EventDescriptor<{ matchIds: { string }, names: { string } }> =
    Net.define("traitor_allies", { matchIds = "{string}", names = "{string}" })
-- To everyone once the round is over: who the traitors and the
-- inspector were, by matchId and name ("" for no inspector).
local Reveal: EventDescriptor<{
    traitorIds: { string },
    traitors: { string },
    inspectorId: string,
    inspector: string,
}> = Net.define("traitor_reveal", {
    traitorIds = "{string}",
    traitors = "{string}",
    inspectorId = "string",
    inspector = "string",
})

-- To each player while there are too few for a round: how many players
-- a round needs, how many more it's waiting for, how many seconds
-- someone killed in the warm-up stays out (0 with the warm-up off), and
-- whether they can let others join (only whoever hosts the game can).
local WarmUp: EventDescriptor<{
    leastPlayers: number,
    missing: number,
    backAfter: number,
    canInvite: boolean,
}> = Net.define("traitor_warm_up", {
    leastPlayers = "number",
    missing = "number",
    backAfter = "number",
    canInvite = "boolean",
})

-- To each player once the round is over, never before: how it went.
-- winner is "crew", "traitor", or "" when a mod ended the round, and
-- seconds is how long play lasted. Each line happened times[i] seconds
-- into play; notes come after them, and you is the line only this
-- player gets (how their round ended). Names travel apart from the
-- words: {1} is names[1], whose matchId is matchIds[1], so each
-- player's game can show a name its own way ("Player 3" in streamer
-- mode).
local Story: EventDescriptor<{
    winner: string,
    why: string,
    seconds: number,
    times: { number },
    lines: { string },
    notes: { string },
    you: string,
    names: { string },
    matchIds: { string },
}> = Net.define("traitor_story", {
    winner = "string",
    why = "string",
    seconds = "number",
    times = "{number}",
    lines = "{string}",
    notes = "{string}",
    you = "string",
    names = "{string}",
    matchIds = "{string}",
})

-- The bodies that have been found: whose, where, and what they were.
local Bodies: EventDescriptor<{ matchIds: { string }, positions: { vector }, names: { string }, roles: { string } }> =
    Net.define("traitor_bodies", { matchIds = "{string}", positions = "{vector}", names = "{string}", roles = "{string}" })
-- To the inspector, from a search: what else the body tells them.
local Clue: EventDescriptor<{ text: string }> = Net.define("traitor_clue", { text = "string" })

-- From a traitor: holding the radio key, or not.
local Radio: EventDescriptor<{ on: boolean }> = Net.define("traitor_radio", { on = "boolean" })

-- Seconds as a clock, like "4:07", for the round's time and the story.
local function clock(seconds: number): string
    local whole = math.max(0, math.floor(seconds))
    return string.format("%d:%02d", whole // 60, whole % 60)
end

return table.freeze({
    clock = clock,
    Round = Round,
    Radio = Radio,
    Allies = Allies,
    Reveal = Reveal,
    WarmUp = WarmUp,
    Story = Story,
    Bodies = Bodies,
    Clue = Clue,
    -- Waiting for players, getting ready, playing, and showing who won.
    WAITING = "waiting",
    PREPARING = "preparing",
    PLAYING = "playing",
    OVER = "over",
    -- Warming up, free for all, while there are too few players for a
    -- round.
    WARM_UP = "warm_up",
    -- Each phase as words, for the corner and the scoreboard.
    PHASE_NAMES = table.freeze({
        waiting = "Waiting",
        preparing = "Getting ready",
        playing = "Playing",
        over = "Next round in",
        warm_up = "Warm-up",
    } :: { [string]: string }),
    -- Each role as a word.
    ROLE_TITLES = table.freeze({ crew = "Crew", traitor = "Traitor", inspector = "Inspector" } :: { [string]: string }),
    -- The scoreboard during a round, and while warming up. During a
    -- round, groups say who's alive (client/scoreboard.luau), so
    -- there's no Status column; Standing gets a bar out of 100.
    ROUND_COLUMNS = {
        {
            label = "Standing",
            value = "traitor:standing",
            max = 100,
            help = "How much the crew trusts them, out of 100. Hurting your own side lowers it, and every round gives 5 back. Below 90 your shots hit softer.",
        },
        { label = "Ping", value = "scoreboard:ping" },
    },
    WARM_UP_COLUMNS = {
        { label = "Kills", value = "scoreboard:kills" },
        { label = "Deaths", value = "scoreboard:deaths" },
        { label = "Ping", value = "scoreboard:ping" },
    },
})
