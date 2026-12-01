--!strict

-- ============================================================
-- Admin: changing the server itself
-- ============================================================
--   map      plays another game mode or map next (Session.next
--            with the one you picked; everyone follows)
--   restart  plays the same game mode and map again
--   say      a line from the server in everyone's chat
--   rank     gives someone a rank, or takes it away
--
-- Ranks follow two rules on top of the gate: you can only give a
-- rank below your own (so a moderator can't make an admin, and a
-- superadmin can't make another superadmin from the game), and you
-- can only change the rank of someone you outrank. The host and
-- the server window can give any rank.
--
-- Changes that touch a rank with the ranks power (one that can
-- hand out ranks itself, like superadmin) have to be confirmed: the
-- menu asks "Are you sure?", and typed, it's
-- "rank bea superadmin confirm".
-- Ranks can be changed for people who aren't here too, by their
-- account id, if they were given in the game.
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local Ranks = require("./ranks")
local Shared = require("../../shared/admin")
local Telling = require("./telling")
local Told = require("../../shared/told")

local LONGEST_MESSAGE = 200

local function changeMap(actor: ServerPlayer?, gameMode: string, map: string): Telling.Said
    local problem = Actions.gate(actor, "map", nil)
    if problem then
        return problem
    end
    local chosen: NextMatchOptions = { gameMode = gameMode, map = if map ~= "" then map else nil }
    local isChanging, failure = pcall(Session.next, chosen)
    if not isChanging then
        return tostring(failure)
    end
    local where = if map ~= "" then `{gameMode} on {map}` else gameMode
    local whereTold: Told.Value = if map ~= "" then Told.make("{mode} on {map}", { mode = gameMode, map = map }) else gameMode
    AdminLog.record(`{AdminLog.who(actor)} changed the map to {where}`)
    AdminLog.publish(actor, `changed the map to {where}`)
    Telling.announce(Told.make("{by} is changing the map to {where}.", { by = Actions.byWho(actor), where = whereTold }))
    return Told.make("Changing to {where}.", { where = whereTold })
end

local function restart(actor: ServerPlayer?): Telling.Said
    local current = Session.current()
    if not current then
        return Told.make("There's no match to restart.")
    end
    return changeMap(actor, current.gameMode.id, current.map.id)
end

local function say(actor: ServerPlayer?, text: string): Telling.Said
    local problem = Actions.gate(actor, "announce", nil)
    local line = string.sub(text, 1, LONGEST_MESSAGE)
    if problem or line == "" then
        return problem or Told.make("Say what? Type the message after the command.")
    end
    AdminLog.record(`{AdminLog.who(actor)} said: {line}`)
    Telling.say(Told.make("[{by}] {line}", { by = Actions.byWho(actor), line = line }))
    return Told.make("Sent.")
end

-- Whether actor may hand out this rank (nil for "take it away").
local function rankProblem(actor: ServerPlayer?, rank: Ranks.Rank?): Telling.Said?
    local problem = Actions.gate(actor, "ranks", nil)
    if problem or not actor or actor.isHost or not rank then
        return problem
    end
    if rank.level >= Ranks.levelOf(actor) then
        return Told.make("You can only give ranks below your own.")
    end
    return nil
end

local NEEDS_CONFIRMING = Told.make(
    "That changes who can give ranks, so it needs confirming: press Confirm in the menu, or add the word confirm to the command."
)

local function canGiveRanks(rank: Ranks.Rank?): boolean
    return rank ~= nil and rank.powers.ranks == true
end

-- Whether a change is allowed; nil when it is. target is nil for
-- someone who isn't here.
local function changeProblem(actor: ServerPlayer?, accountId: string, rank: Ranks.Rank?, target: ServerPlayer?): Telling.Said?
    local problem = rankProblem(actor, rank)
    if problem then
        return problem
    elseif target and actor and target ~= actor then
        return Actions.gate(actor, "ranks", target)
    end
    local current = Ranks.rankOfAccount(accountId)
    if not target and actor and not actor.isHost and current and current.level >= Ranks.levelOf(actor) then
        return Told.make("Their rank is the same as yours or higher, so you can't change it.")
    end
    return nil
end

type Change = { accountId: string, name: string, rankName: string, confirmed: boolean, seconds: number? }

local function askToConfirm(actor: ServerPlayer, change: Change, rank: Ranks.Rank?)
    local question = if rank
        then `Make {change.name} {rank.title}? They'll be able to give and take ranks too.`
        else `Take away {change.name}'s rank? They can give and take ranks now.`
    Net.sendTo(Shared.ConfirmRank, actor, {
        accountId = change.accountId,
        rank = if rank then rank.name else "",
        question = question,
    })
end

local function applyChange(actor: ServerPlayer?, change: Change, target: ServerPlayer?): Telling.Said
    local taking = change.rankName == "" or change.rankName == "player" or change.rankName == "none"
    local rank = if taking then nil else Ranks.named(change.rankName)
    if not taking and not rank then
        return Told.make("There's no rank called \"{rank}\". Type ranks to see them.", { rank = change.rankName })
    end
    local problem = changeProblem(actor, change.accountId, rank, target)
    local changesRankGivers = canGiveRanks(rank) or canGiveRanks(Ranks.rankOfAccount(change.accountId))
    if problem then
        return problem
    elseif changesRankGivers and actor and not change.confirmed then
        askToConfirm(actor, change, rank)
        return NEEDS_CONFIRMING
    end
    local failure = Ranks.give(change.accountId, if rank then rank.name else "", change.name, Actions.byName(actor), change.seconds)
    if failure then
        return failure
    end
    local length = if change.seconds then ` {Actions.lengthText(change.seconds)}` else ""
    local said = if rank then `gave {change.name} the rank {rank.title}{length}` else `took away {change.name}'s rank`
    AdminLog.record(`{AdminLog.who(actor)} {said} ({change.accountId})`)
    AdminLog.publish(actor, said)
    Telling.announce(if not rank then Told.make("{by} took away {name}'s rank.", { by = Actions.byWho(actor), name = change.name })
        elseif change.seconds then Told.make("{by} gave {name} the rank {rank} {length}.", {
            by = Actions.byWho(actor),
            name = change.name,
            rank = rank.title,
            length = Told.length(change.seconds),
        })
        else Told.make("{by} gave {name} the rank {rank}.", { by = Actions.byWho(actor), name = change.name, rank = rank.title }))
    if target then
        Telling.showRank(target)
    end
    if not rank then
        return Told.make("Done: took away {name}'s rank.", { name = change.name })
    elseif change.seconds then
        return Told.make("Done: gave {name} the rank {rank} {length}.", {
            name = change.name,
            rank = rank.title,
            length = Told.length(change.seconds),
        })
    end
    return Told.make("Done: gave {name} the rank {rank}.", { name = change.name, rank = rank.title })
end

local function setRank(actor: ServerPlayer?, target: ServerPlayer, rankName: string, confirmed: boolean, seconds: number?): Telling.Said
    local account = target.accountId
    if not account then
        return Told.make("{name} has no account id, so their rank can't be kept.", { name = target.name })
    end
    return applyChange(actor, { accountId = account, name = target.name, rankName = rankName, confirmed = confirmed, seconds = seconds }, target)
end

-- By account id, for the menu: whoever it is, here or not.
local function setRankOf(actor: ServerPlayer?, accountId: string, rankName: string, confirmed: boolean, seconds: number?): Telling.Said
    for _, player in Players.all() do
        if player.accountId == accountId then
            return setRank(actor, player, rankName, confirmed, seconds)
        end
    end
    local known = Ranks.givenTo(accountId)
    if not known then
        return Told.make("They have no rank given in the game. Ranks for people who aren't here can only be taken away or changed.")
    end
    return applyChange(actor, { accountId = accountId, name = known.name, rankName = rankName, confirmed = confirmed, seconds = seconds }, nil)
end

return table.freeze({
    changeMap = changeMap,
    restart = restart,
    say = say,
    setRank = setRank,
    setRankOf = setRankOf,
    canGiveRanks = canGiveRanks,
})
