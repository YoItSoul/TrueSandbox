--!strict

-- ============================================================
-- Admin: ranks.toml, the ranks changed in the game
-- ============================================================
-- When someone makes, changes, or removes a rank on the admin
-- menu's Ranks page, it's saved here: ranks.toml in this mod's own
-- data folder (data/admin/ranks.toml in the server folder), written
-- with Files and read back with Config.parse. It's plain TOML in the
-- same [ranks.<name>] form as admin.toml, so the host can read it,
-- copy a rank into admin.toml, or change it while the server is
-- stopped.
--
-- admin.toml stays the host's own: the game never writes it, and a
-- rank written there wins over the same rank here.
--
-- A ranks.toml with a mistake in it is never written over: ranks
-- can't be changed in the game until the host fixes it, so a typo
-- never costs them their changes.
-- ============================================================

local LimitLists = require("./limit_lists")
local RankFile = require("./rank_file")
local Shared = require("../../shared/admin")

local FILE = "ranks.toml"

local HEADER = [[
# Ranks made or changed in the game, on the admin menu's Ranks page. The admin mod writes this
# file each time someone changes a rank there, and reads it when the server starts and on
# admin_reload. A rank in admin.toml's [ranks] wins over the same rank here.
# You can change this file while the server is stopped. Delete it to go back to the built-in
# ranks and admin.toml's.
# Help: truedocs.studioblack.dev/host/admins/#editing-ranks-in-the-game
]]

export type Read = { edited: RankFile.Edited, problem: string? }

-- What ranks.toml says, or the mistake that stops it being read.
local function read(): Read
    if not Files.exists(FILE) then
        return { edited = RankFile.noEdits() }
    end
    local contents = Files.read(FILE)
    if contents.problem or not contents.text then
        return { edited = RankFile.noEdits(), problem = contents.problem or "it couldn't be read." }
    end
    local parsed = Config.parse(contents.text, FILE)
    if parsed.problem or not parsed.values then
        return { edited = RankFile.noEdits(), problem = parsed.problem or "it couldn't be read." }
    end
    local found: { string } = {}
    local edited = RankFile.readEdited(parsed.values :: any, found)
    return { edited = edited, problem = if #found > 0 then table.concat(found, " ") else nil }
end

-- Text as a TOML string: in quotes, with quotes and backslashes
-- escaped. Titles never have line breaks (the editor takes them out).
local function quoted(text: string): string
    local escaped = string.gsub(text, "\\", "\\\\")
    escaped = string.gsub(escaped, '"', '\\"')
    return `"{escaped}"`
end

local function powersText(rank: RankFile.Rank): string
    local names: { string } = {}
    for _, power in Shared.POWERS do
        if rank.powers[power] then
            table.insert(names, quoted(power))
        end
    end
    local others: { string } = {}
    for power in rank.powers do
        if not table.find(Shared.POWERS, power) then
            table.insert(others, quoted(power))
        end
    end
    table.sort(others)
    table.move(others, 1, #others, #names + 1, names)
    return `[{table.concat(names, ", ")}]`
end

local function rankText(rank: RankFile.Rank): string
    local hours = if rank.longestBanSeconds then rank.longestBanSeconds / Shared.HOUR else 0
    local lines = {
        `[ranks.{rank.name}]`,
        `title = {quoted(rank.title)}`,
        `level = {rank.level}`,
        `powers = {powersText(rank)}`,
        `longest_ban_hours = {hours}`,
    }
    if rank.limits and next(rank.limits) then
        table.insert(lines, `limits = {LimitLists.text(rank.limits)}`)
    end
    return table.concat(lines, "\n")
end

local function textOf(edited: RankFile.Edited): string
    local parts = { HEADER }
    local removed: { string } = {}
    for name in edited.removed do
        table.insert(removed, quoted(name))
    end
    table.sort(removed)
    if #removed > 0 then
        table.insert(parts, `# Built-in ranks removed in the game.\nremoved = [{table.concat(removed, ", ")}]\n`)
    end
    local ranks: { RankFile.Rank } = {}
    for _, rank in edited.ranks do
        table.insert(ranks, rank)
    end
    table.sort(ranks, function(first: RankFile.Rank, second: RankFile.Rank)
        return if first.level ~= second.level then first.level > second.level else first.name < second.name
    end)
    for _, rank in ranks do
        table.insert(parts, rankText(rank) .. "\n")
    end
    return table.concat(parts, "\n")
end

-- Writes ranks.toml; gives back why not, or nil once it's saved.
local function write(edited: RankFile.Edited): string?
    local change = Files.write(FILE, textOf(edited))
    return change.problem
end

return table.freeze({ read = read, write = write, FILE = FILE })
