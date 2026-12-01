--!strict

-- ============================================================
-- Admin: changing ranks in the game
-- ============================================================
-- On the admin menu's Ranks page, or typed as rankedit, anyone
-- whose rank has the ranks power can make a rank, rename it, move it
-- up or down, change its powers and its longest ban, or remove it.
-- Each change is saved to ranks.toml (modules/rank_edits.luau) and
-- works at once: everyone's game hears their rank again.
--
-- The rules, all checked here on the server:
--   * You can only change ranks below your own, and a rank you
--     change stays below your level.
--   * You can only give a rank powers your own rank has, and it
--     can't ban for longer than you can. Nobody can make a rank
--     stronger than their own.
--   * Superadmin can't be changed or removed in the game: it always
--     has every power and the top level, so the server can never be
--     locked out of it.
--   * A rank written in admin.toml can only be changed there.
--   * Giving or taking the ranks power, and removing a rank someone
--     has, need confirming.
--
-- Undo takes back the last change. The last 20 are kept until the
-- server stops, and undoing follows the same rules: you can only
-- undo what you could have done yourself.
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local RankFile = require("./rank_file")
local Ranks = require("./ranks")
local Shared = require("../../shared/admin")
local Telling = require("./telling")
local Told = require("../../shared/told")

type Rank = RankFile.Rank
type Edited = RankFile.Edited
-- label is the change in English, for the log and the menu; told is
-- the same in each player's language.
type Undo = { label: string, told: Told.Said, before: Edited, given: { [string]: Ranks.GivenRank } }
type Label = { text: string, told: Told.Said }
type Asked = (question: string) -> ()

-- What the menu asks a rank to become.
export type Wanted = { title: string, level: number, powers: { string }, banHours: number }

local MOST_UNDOS = 20
local LONGEST_TITLE = 32
local LONGEST_NAME = 24
local NAME_PATTERN = "^%l[%l%d_]*$"
local OTHER_MODS_PERMISSION = "^[%l%d_]+:[%l%d_]+$"
-- "rank bea player" takes a rank away, so these can't be ranks.
local NOT_NAMES = table.freeze({ player = true, none = true } :: { [string]: boolean })
local NEEDS_CONFIRMING = Told.make("That needs confirming: press Confirm in the menu, or add the word confirm to the command.")

local undos: { Undo } = {}

local function copyOf(edited: Edited): Edited
    return { ranks = table.clone(edited.ranks), removed = table.clone(edited.removed) }
end

-- A new rank like an old one, with some parts changed. Ranks are
-- never changed in place, so undo can keep the old ones.
local function changed(rank: Rank, title: string, level: number, powers: { [string]: boolean }, longest: number?): Rank
    return {
        name = rank.name,
        title = title,
        level = level,
        powers = powers,
        longestBanSeconds = longest,
        limits = rank.limits,
        source = "the game",
    }
end

local function withLevel(rank: Rank, level: number): Rank
    return changed(rank, rank.title, level, table.clone(rank.powers), rank.longestBanSeconds)
end

-- ============================================================
-- 1. The rules
-- ============================================================

local function topLevel(): number
    local top = Ranks.named(RankFile.TOP_RANK)
    return if top then top.level else RankFile.HIGHEST_LEVEL
end

-- The highest level actor may give a rank: below their own and
-- below superadmin's.
local function highestFor(actor: ServerPlayer?): number
    return math.min(Ranks.levelOf(actor), topLevel()) - 1
end

-- Whether actor may change this rank at all.
local function changeProblem(actor: ServerPlayer?, rank: Rank): Telling.Said?
    local problem = Actions.gate(actor, "ranks", nil)
    if problem then
        return problem
    elseif rank.name == RankFile.TOP_RANK then
        return Told.make("Superadmin always has every power and the top level, so it can't be changed in the game. That way nobody can lock the server out of it.")
    elseif rank.source == "admin.toml" then
        return Told.make("{rank} is set in admin.toml, so it can only be changed there.", { rank = rank.title })
    elseif rank.level >= Ranks.levelOf(actor) then
        return Told.make("{rank} is your own rank or above it, so you can't change it.", { rank = rank.title })
    end
    return nil
end

local function actorHas(actor: ServerPlayer?, power: string): boolean
    if not actor then
        return true
    end
    local asked, answer = pcall(function(): boolean
        return Permissions.has(actor, power)
    end)
    return asked and answer == true
end

-- Whether a rank as it would be is within actor's own power: a level
-- they may give, powers they have themselves (only the ones it gains
-- are checked), and bans no longer than theirs.
local function strengthProblem(actor: ServerPlayer?, before: Rank?, after: Rank): Told.Told?
    local highest = highestFor(actor)
    if after.level % 1 ~= 0 or after.level < 1 or after.level > highest then
        return Told.make("A rank's level has to be a whole number from 1 to {highest}, below yours and below superadmin's.", { highest = highest })
    end
    for power in after.powers do
        local isNew = not before or not before.powers[power]
        if isNew and not actorHas(actor, power) then
            return Told.make("Your rank doesn't have the {power} power, so you can't give it to a rank.", { power = power })
        end
    end
    local own = if actor then Ranks.rankOf(actor) else nil
    local ownLongest = if own then own.longestBanSeconds else nil
    local longest = after.longestBanSeconds or math.huge
    local longestBefore = if before and before.powers.ban then before.longestBanSeconds or math.huge else 0
    if after.powers.ban and ownLongest and longest > ownLongest and longest > longestBefore then
        return Told.make("Your rank can ban for {hours} hours at most, so a rank you change can't ban for longer.", { hours = ownLongest / Shared.HOUR })
    end
    return nil
end

local function nameProblem(name: string): Told.Told?
    if #name > LONGEST_NAME or not string.match(name, NAME_PATTERN) then
        return Told.make("A rank's name is one word of lowercase letters, digits, and _, starting with a letter, like helper.")
    elseif NOT_NAMES[name] or RankFile.currentName(name) ~= name then
        return Told.make("\"{name}\" can't be a rank's name.", { name = name })
    elseif Ranks.named(name) then
        return Told.make("There's a rank called {name} already.", { name = name })
    end
    return nil
end

-- A title as it's kept: one line, no longer than 32 letters.
local function cleanTitle(text: string): string
    local oneLine = string.gsub(text, "%c", " ")
    local trimmed = string.match(oneLine, "^%s*(.-)%s*$") or ""
    if not utf8.len(trimmed) then
        return ""
    end
    local cut = utf8.offset(trimmed, LONGEST_TITLE + 1)
    return if cut then string.sub(trimmed, 1, cut - 1) else trimmed
end

local function changesRankGivers(before: Rank?, after: Rank?): boolean
    local had = before ~= nil and before.powers.ranks == true
    local has = after ~= nil and after.powers.ranks == true
    return had ~= has
end

-- ============================================================
-- 2. Saving a change
-- ============================================================

local function tellEveryone()
    for _, player in Players.all() do
        Telling.showRank(player)
    end
end

-- Saves the ranks as they'll be, takes a removed rank from those it
-- was given to, keeps what it was for undo, and tells everyone.
local function commit(actor: ServerPlayer?, label: Label, after: Edited, takenRank: string?): Telling.Said
    local before = copyOf(Ranks.edited())
    local failure = Ranks.useEdited(after)
    if failure then
        return failure
    end
    local given: { [string]: Ranks.GivenRank } = if takenRank then Ranks.takeFromEveryone(takenRank) else {}
    table.insert(undos, { label = label.text, told = label.told, before = before, given = given })
    if #undos > MOST_UNDOS then
        table.remove(undos, 1)
    end
    tellEveryone()
    AdminLog.record(`{AdminLog.who(actor)} {label.text}`)
    AdminLog.publish(actor, label.text)
    Telling.tellOtherStaff(Told.make("{by} {change}.", { by = Actions.byWho(actor), change = label.told }), { actor })
    return Told.make("Done: {change}.", { change = label.told })
end

local function replacing(rank: Rank): Edited
    local after = copyOf(Ranks.edited())
    after.ranks[rank.name] = rank
    after.removed[rank.name] = nil
    return after
end

-- ============================================================
-- 3. The changes
-- ============================================================

local function make(actor: ServerPlayer?, name: string, title: string): Telling.Said
    local problem: Telling.Said? = Actions.gate(actor, "ranks", nil) or nameProblem(name)
    if problem then
        return problem
    end
    local shown = cleanTitle(if title ~= "" then title else (string.gsub(name, "_", " ")))
    local rank: Rank = { name = name, title = shown, level = 1, powers = {}, source = "the game" }
    problem = strengthProblem(actor, nil, rank)
    if problem then
        return problem
    end
    local label: Label = { text = `made the rank {shown}`, told = Told.make("made the rank {rank}", { rank = shown }) }
    return commit(actor, label, replacing(rank))
end

local function listOf(powers: { string }): string
    return table.concat(powers, ", ")
end

-- The parts of a change one after another, with commas between.
-- Each but the last is its own Told ("{line},"), so the whole stays
-- shallow enough to show.
local function joined(parts: { Label }): Label
    local texts: { string } = {}
    local tolds: { Told.Said } = {}
    for index, part in parts do
        table.insert(texts, part.text)
        local told: Told.Said = if index < #parts then Told.make("{line},", { line = part.told }) else part.told
        table.insert(tolds, told)
    end
    return { text = table.concat(texts, ", "), told = if #parts == 1 then parts[1].told else Told.join(tolds) }
end

-- What changed between two versions of a rank, for the log and undo.
local function describe(before: Rank, after: Rank): Label
    local parts: { Label } = {}
    local function add(text: string, told: Told.Told)
        table.insert(parts, { text = text, told = told })
    end
    if before.title ~= after.title then
        add(`renamed {before.title} to {after.title}`, Told.make("renamed {old} to {new}", { old = before.title, new = after.title }))
    end
    if before.level ~= after.level then
        add(`moved {after.title} to level {after.level}`, Told.make("moved {rank} to level {level}", { rank = after.title, level = after.level }))
    end
    local gained: { string } = {}
    local lost: { string } = {}
    for power in after.powers do
        if not before.powers[power] then
            table.insert(gained, power)
        end
    end
    for power in before.powers do
        if not after.powers[power] then
            table.insert(lost, power)
        end
    end
    table.sort(gained)
    table.sort(lost)
    if #gained > 0 then
        add(`gave {after.title} {listOf(gained)}`, Told.make("gave {rank} {powers}", { rank = after.title, powers = listOf(gained) }))
    end
    if #lost > 0 then
        add(`took {listOf(lost)} from {after.title}`, Told.make("took {powers} from {rank}", { powers = listOf(lost), rank = after.title }))
    end
    local longest = after.longestBanSeconds
    if before.longestBanSeconds ~= longest then
        local hours = if longest then `up to {longest / Shared.HOUR} hours` else "any length"
        add(
            `let {after.title} ban for {hours}`,
            if longest
                then Told.make("let {rank} ban for up to {hours} hours", { rank = after.title, hours = longest / Shared.HOUR })
                else Told.make("let {rank} ban for any length", { rank = after.title })
        )
    end
    return joined(parts)
end

-- Changes a rank to after, if actor may.
local function change(actor: ServerPlayer?, before: Rank, after: Rank, confirmed: boolean, ask: Asked?): Telling.Said
    local problem = changeProblem(actor, before) or strengthProblem(actor, before, after)
    if problem then
        return problem
    elseif after.title == "" then
        return Told.make("Give the rank a title.")
    end
    local label = describe(before, after)
    if label.text == "" then
        return Told.make("Nothing changed.")
    end
    if changesRankGivers(before, after) and actor and not confirmed then
        if ask then
            ask(`Change {before.title}? This changes whether {before.title} can give and take ranks.`)
        end
        return NEEDS_CONFIRMING
    end
    return commit(actor, label, replacing(after))
end

local function ownPowersFrom(list: { string }, rank: Rank): { [string]: boolean }
    local powers: { [string]: boolean } = {}
    for _, power in list do
        if table.find(Shared.POWERS, power) then
            powers[power] = true
        end
    end
    for power in rank.powers do
        if not table.find(Shared.POWERS, power) then
            powers[power] = true
        end
    end
    return powers
end

local function save(actor: ServerPlayer?, rank: Rank, wanted: Wanted, confirmed: boolean, ask: Asked?): Telling.Said
    local longest = if wanted.banHours > 0 then wanted.banHours * Shared.HOUR else nil
    local after = changed(rank, cleanTitle(wanted.title), wanted.level, ownPowersFrom(wanted.powers, rank), longest)
    return change(actor, rank, after, confirmed, ask)
end

-- The nearest rank above (or below) this one.
local function neighbour(rank: Rank, isUp: boolean): Rank?
    local nearest: Rank? = nil
    for _, other in Ranks.sorted() do
        local isPast = if isUp then other.level > rank.level else other.level < rank.level
        local isNearer = nearest == nil or (if isUp then other.level < nearest.level else other.level > nearest.level)
        if isPast and isNearer then
            nearest = other
        end
    end
    return nearest
end

-- Moves a rank past the one above or below it: the two swap levels,
-- or when the other can't be changed, this one goes just past it.
local function move(actor: ServerPlayer?, rank: Rank, isUp: boolean): Telling.Said
    local problem: Telling.Said? = changeProblem(actor, rank)
    local other = neighbour(rank, isUp)
    if problem then
        return problem
    elseif not other then
        return Told.make(if isUp then "{rank} is already the highest rank." else "{rank} is already the lowest rank.", { rank = rank.title })
    end
    local after = copyOf(Ranks.edited())
    local isSwap = changeProblem(actor, other) == nil
    local moved = withLevel(rank, if isSwap then other.level else other.level + (if isUp then 1 else -1))
    problem = strengthProblem(actor, rank, moved)
    if problem then
        return problem
    end
    after.ranks[rank.name] = moved
    if isSwap then
        after.ranks[other.name] = withLevel(other, rank.level)
    end
    local values = { rank = rank.title, other = other.title }
    local label: Label = {
        text = `moved {rank.title} {if isUp then "above" else "below"} {other.title}`,
        told = Told.make(if isUp then "moved {rank} above {other}" else "moved {rank} below {other}", values),
    }
    return commit(actor, label, after)
end

local function remove(actor: ServerPlayer?, rank: Rank, confirmed: boolean, ask: Asked?): Telling.Said
    local problem = changeProblem(actor, rank)
    if problem then
        return problem
    end
    local inFile, inGame = Ranks.holders(rank.name)
    if #inFile > 0 then
        return Told.make("admin.toml gives {rank} to {count} people, so take them out of it first.", { rank = rank.title, count = #inFile })
    end
    local needsAsking = #inGame > 0 or rank.powers.ranks == true
    if needsAsking and actor and not confirmed then
        if ask then
            local who = if #inGame == 1 then "1 person has it" else `{#inGame} people have it`
            ask(`Remove {rank.title}? {who}, and they'll lose it. Undo gives it back.`)
        end
        return NEEDS_CONFIRMING
    end
    local after = copyOf(Ranks.edited())
    after.ranks[rank.name] = nil
    after.removed[rank.name] = if RankFile.builtIn(rank.name) then true else nil
    local taken = if #inGame > 0 then ` and took it from {#inGame} ` .. (if #inGame == 1 then "person" else "people") else ""
    local label: Label = {
        text = `removed the rank {rank.title}{taken}`,
        told = if #inGame > 0
            then Told.make("ranks.removed_and_taken", { rank = rank.title, count = #inGame })
            else Told.make("removed the rank {rank}", { rank = rank.title }),
    }
    return commit(actor, label, after, rank.name)
end

-- What a rank would be once an undo puts ranks.toml back to before.
-- A rank in admin.toml stays as admin.toml says.
local function rankAfterUndo(name: string, before: Edited): Rank?
    local current = Ranks.named(name)
    if current and current.source == "admin.toml" then
        return current
    end
    return before.ranks[name] or (if before.removed[name] then nil else RankFile.builtIn(name))
end

-- Whether two versions of a rank are the same in every part.
local function isSameRank(first: Rank?, second: Rank?): boolean
    if first == nil or second == nil then
        return first == second
    elseif first.title ~= second.title or first.level ~= second.level then
        return false
    elseif first.longestBanSeconds ~= second.longestBanSeconds then
        return false
    end
    for power in first.powers do
        if not second.powers[power] then
            return false
        end
    end
    for power in second.powers do
        if not first.powers[power] then
            return false
        end
    end
    return true
end

-- Whether actor could have made the change that undoing would make.
local function undoProblem(actor: ServerPlayer?, now: Edited, before: Edited): Telling.Said?
    local names: { [string]: boolean } = {}
    for _, list in { now.ranks, before.ranks, now.removed, before.removed } :: { { [string]: any } } do
        for name in list do
            names[name] = true
        end
    end
    for name in names do
        local current = Ranks.named(name)
        local back = rankAfterUndo(name, before)
        local problem: Telling.Said? = if isSameRank(current, back) then nil
            else (if current then changeProblem(actor, current) else nil)
                or (if back then strengthProblem(actor, current, back) else nil)
        if problem then
            return problem
        end
    end
    return nil
end

local function undo(actor: ServerPlayer?): Telling.Said
    local last = undos[#undos]
    local problem: Telling.Said? = Actions.gate(actor, "ranks", nil)
    if problem then
        return problem
    elseif not last then
        return Told.make("There's nothing to undo.")
    end
    problem = undoProblem(actor, Ranks.edited(), last.before)
    if problem then
        return Told.make("You can't undo \"{change}\": {problem}", { change = last.told, problem = problem })
    end
    local failure = Ranks.useEdited(copyOf(last.before))
    if failure then
        return failure
    end
    table.remove(undos)
    Ranks.giveBack(last.given)
    tellEveryone()
    AdminLog.record(`{AdminLog.who(actor)} undid: {last.label}`)
    AdminLog.publish(actor, `undid: {last.label}`)
    Telling.tellOtherStaff(Told.make("{by} undid: {change}.", { by = Actions.byWho(actor), change = last.told }), { actor })
    return Told.make("Undone: {change}.", { change = last.told })
end

-- ============================================================
-- 4. Typed: rankedit
-- ============================================================

local USAGE = Told.make(
    "Type rankedit new <name> [title], rankedit <rank> title <title>, level <number>, up, down, give <power>, take <power>, bans <hours> (0 for any length), remove, or rankedit undo."
)

local function powerProblem(power: string): Told.Told?
    if table.find(Shared.POWERS, power) or string.match(power, OTHER_MODS_PERMISSION) then
        return nil
    end
    return Told.make(
        "\"{power}\" isn't a power. Powers: {powers}, or another mod's permission by its full name.",
        { power = power, powers = table.concat(Shared.POWERS, ", ") }
    )
end

local function typedChange(caller: ServerPlayer?, rank: Rank, what: string, value: string, confirmed: boolean): Telling.Said
    local powers = table.clone(rank.powers)
    if what == "title" then
        return change(caller, rank, changed(rank, cleanTitle(value), rank.level, powers, rank.longestBanSeconds), confirmed, nil)
    elseif what == "level" then
        return change(caller, rank, withLevel(rank, tonumber(value) or -1), confirmed, nil)
    elseif what == "bans" then
        local hours = tonumber(value) or 0
        local longest = if hours > 0 then hours * Shared.HOUR else nil
        return change(caller, rank, changed(rank, rank.title, rank.level, powers, longest), confirmed, nil)
    elseif what == "give" or what == "take" then
        local problem = powerProblem(value)
        if problem then
            return problem
        end
        powers[value] = if what == "give" then true else nil
        return change(caller, rank, changed(rank, rank.title, rank.level, powers, rank.longestBanSeconds), confirmed, nil)
    end
    return USAGE
end

local function typed(caller: ServerPlayer?, words: { string }): Telling.Said
    local first = string.lower(words[1] or "")
    local confirmed = string.lower(words[#words] or "") == "confirm"
    if first == "undo" then
        return undo(caller)
    elseif first == "new" then
        return make(caller, string.lower(words[2] or ""), table.concat(words, " ", 3))
    end
    local rank = Ranks.named(first)
    local what = string.lower(words[2] or "")
    if not rank then
        return if first == "" then USAGE else Told.make("There's no rank called \"{rank}\". Type ranks to see them.", { rank = first })
    elseif what == "up" or what == "down" then
        return move(caller, rank, what == "up")
    elseif what == "remove" then
        return remove(caller, rank, confirmed, nil)
    end
    local last = if confirmed then #words - 1 else #words
    return typedChange(caller, rank, what, table.concat(words, " ", 3, last), confirmed)
end

-- ============================================================
-- 5. The menu
-- ============================================================

local function powersText(rank: Rank): string
    local names: { string } = {}
    for _, power in Shared.POWERS do
        if rank.powers[power] then
            table.insert(names, power)
        end
    end
    return table.concat(names, ",")
end

-- What every rank is, for the Ranks page's editor.
local function send(asker: ServerPlayer)
    local lists = {
        names = {},
        titles = {},
        levels = {},
        powers = {},
        banHours = {},
        sources = {},
        canChange = {},
        whyNot = {},
        holders = {},
    }
    for _, rank in Ranks.sorted() do
        local whyNot = changeProblem(asker, rank)
        local inFile, inGame = Ranks.holders(rank.name)
        table.insert(lists.names, rank.name)
        table.insert(lists.titles, rank.title)
        table.insert(lists.levels, rank.level)
        table.insert(lists.powers, powersText(rank))
        table.insert(lists.banHours, if rank.longestBanSeconds then rank.longestBanSeconds / Shared.HOUR else 0)
        table.insert(lists.sources, rank.source :: string)
        table.insert(lists.canChange, whyNot == nil)
        table.insert(lists.whyNot, if whyNot then Telling.textOf(whyNot) else "")
        table.insert(lists.holders, #inFile + #inGame)
    end
    local givable: { string } = {}
    for _, power in Shared.POWERS do
        if Ranks.has(asker, power) then
            table.insert(givable, power)
        end
    end
    local last = undos[#undos]
    Net.sendTo(Shared.RankDefinitions, asker, {
        names = lists.names,
        titles = lists.titles,
        levels = lists.levels,
        powers = lists.powers,
        banHours = lists.banHours,
        sources = lists.sources,
        canChange = lists.canChange,
        whyNot = lists.whyNot,
        holders = lists.holders,
        givable = givable,
        highest = highestFor(asker),
        undo = if last and Ranks.has(asker, "ranks") then last.label else "",
    })
end

local LONGEST_TEXT = 200

-- One request from the menu. Its answer goes to the asker's chat
-- and the bottom of their menu.
local function fromMenu(asker: ServerPlayer, asked: Shared.EditRankPayload): Telling.Said
    local function ask(question: string)
        Net.sendTo(Shared.ConfirmRankEdit, asker, { question = question })
    end
    local name = string.lower(string.sub(asked.rank, 1, LONGEST_TEXT))
    if asked.action == "undo" then
        return undo(asker)
    elseif asked.action == "make" then
        return make(asker, name, string.sub(asked.title, 1, LONGEST_TEXT))
    end
    local rank = Ranks.named(name)
    if not rank then
        return Told.make("There's no rank called \"{rank}\" any more.", { rank = name })
    elseif asked.action == "up" or asked.action == "down" then
        return move(asker, rank, asked.action == "up")
    elseif asked.action == "remove" then
        return remove(asker, rank, asked.confirmed, ask)
    elseif asked.action == "save" then
        local wanted = { title = string.sub(asked.title, 1, LONGEST_TEXT), level = asked.level, powers = asked.powers, banHours = asked.banHours }
        return save(asker, rank, wanted, asked.confirmed, ask)
    end
    return Told.make("The admin menu doesn't know \"{action}\".", { action = asked.action })
end

return table.freeze({
    typed = typed,
    send = send,
    fromMenu = fromMenu,
})
