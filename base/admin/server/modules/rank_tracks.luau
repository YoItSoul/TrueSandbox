--!strict

-- ============================================================
-- Admin: promote and demote along a track
-- ============================================================
--   promote <player> [track] [confirm]   up one rank on the track
--   demote <player> [track] [confirm]    down one rank
--
-- A track is a ladder of ranks in admin.toml's [tracks]
-- (modules/track_file.luau). With only one track, its name can be
-- left out. Promoting someone with no rank gives them the track's
-- first; demoting someone on its first takes their rank away.
--
-- Each step is the same as typing rank bea moderator: the same
-- checks (only ranks below your own, only people you outrank), the
-- same confirm for ranks that give ranks, the same line in chat and
-- the admin log. A step is for good, not for a while.
-- ============================================================

local CommandWords = require("./command_words")
local Ranks = require("./ranks")
local ServerActions = require("./server_actions")
local Told = require("../../shared/told")

local CONFIRM = "confirm"
local NO_RANK = "player"

local function trackNames(): string
    local names: { string } = {}
    for name in Ranks.tracks() do
        table.insert(names, name)
    end
    table.sort(names)
    return table.concat(names, ", ")
end

-- The track a typed word means and its name, or why there isn't one.
-- An empty word means the only track, when there's one.
local function trackNamed(word: string): ({ string }?, string, Told.Told?)
    local tracks = Ranks.tracks()
    if next(tracks) == nil then
        return nil, "", Told.make("There are no rank tracks. A host adds one in admin.toml: [tracks.staff] with ranks = [\"helper\", \"moderator\", \"admin\"].")
    elseif word ~= "" then
        local track = tracks[word]
        local problem = if track then nil
            else Told.make("There's no track called \"{track}\". The tracks are: {tracks}.", { track = word, tracks = trackNames() })
        return track, word, problem
    end
    local onlyName = next(tracks)
    if onlyName and next(tracks, onlyName) == nil then
        return tracks[onlyName], onlyName, nil
    end
    return nil, "", Told.make("Which track? Add its name, like promote bea {track}. The tracks are: {tracks}.", {
        track = tostring(onlyName),
        tracks = trackNames(),
    })
end

-- The rank one step along the track from where player is now: up
-- is +1, down is -1. Gives back the rank's name ("player" for none),
-- or nil and why not.
local function nextRank(player: ServerPlayer, track: { string }, trackName: string, step: number): (string?, Told.Told?)
    local current = Ranks.rankOf(player)
    local at = if current then table.find(track, current.name) else 0
    if current and not at then
        return nil, Told.make("{name} is {rank}, which isn't on the {track} track.", { name = player.name, rank = current.title, track = trackName })
    end
    local place = (at :: number) + step
    if place > #track then
        return nil, Told.make("{name} is already {rank}, the top of the {track} track.", {
            name = player.name,
            rank = (current :: Ranks.Rank).title,
            track = trackName,
        })
    elseif place < 0 then
        return nil, Told.make("{name} has no rank on the {track} track to take away.", { name = player.name, track = trackName })
    end
    return if place == 0 then NO_RANK else track[place], nil
end

local function move(caller: ServerPlayer?, words: { string }, step: number): Told.Said
    local confirmed = false
    local trackWord = ""
    for index = 2, #words do
        local word = string.lower(words[index])
        confirmed = confirmed or word == CONFIRM
        trackWord = if word ~= CONFIRM then word else trackWord
    end
    local track, trackName, unknown = trackNamed(trackWord)
    if not track then
        return unknown or ""
    end
    return CommandWords.onOne(caller, words, function(player): Told.Said
        local rankName, problem = nextRank(player, track, trackName, step)
        return if rankName then ServerActions.setRank(caller, player, rankName, confirmed, nil) else problem or ""
    end)
end

local function promote(caller: ServerPlayer?, words: { string }): Told.Said
    return move(caller, words, 1)
end

local function demote(caller: ServerPlayer?, words: { string }): Told.Said
    return move(caller, words, -1)
end

return table.freeze({ promote = promote, demote = demote })
