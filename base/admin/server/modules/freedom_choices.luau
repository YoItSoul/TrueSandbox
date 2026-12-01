--!strict

-- ============================================================
-- Admin: what everyone may do to themselves
-- ============================================================
--   freedom                        lists them, and who may now
--   freedom noclip everyone        lets everyone fly through walls
--   freedom god nobody             lets nobody turn off damage
--   freedom noclip vip             only the vip role
--
-- Freedoms are the engine's (Freedoms.set): noclip, god, and any a
-- mod adds. The spawn menu's Server tab switches them too, for
-- whoever has the map power, through this file (the
-- "spawn_menu:choose_freedom" ask below). Players' own use
-- of them is never logged; changing who may is, like any staff
-- choice about the server. A game mode's lock (a round in
-- progress) still wins until it lifts.
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local Ranks = require("./ranks")
local Telling = require("./telling")
local Told = require("../../shared/told")

local function find(name: string): FreedomDescriptor?
    for _, freedom in Freedoms.all() do
        if freedom.name == name then
            return freedom
        end
    end
    return nil
end

local function whoText(who: string): string
    if who == "everyone" or who == "nobody" then
        return string.upper(string.sub(who, 1, 1)) .. string.sub(who, 2)
    end
    return if who == "staff" then "Only staff" else `Only the {who} role`
end

-- The same, in each player's language.
local function whoTold(who: string): Told.Told
    if who == "everyone" or who == "nobody" then
        return Told.make(if who == "everyone" then "Everyone" else "Nobody")
    end
    return if who == "staff" then Told.make("Only staff") else Told.make("Only the {role} role", { role = who })
end

local function list(): Told.Said
    local lines: { Told.Said } = {}
    local all = Freedoms.all()
    for index, freedom in all do
        local values: { [string]: Told.Value } =
            { freedom = freedom.name, who = whoTold(freedom.who), title = freedom.title, reason = freedom.lockReason or "" }
        local line = if freedom.lockReason
            then Told.make("{freedom}: {who} may {title} (off for now: {reason})", values)
            else Told.make("{freedom}: {who} may {title}", values)
        local entry: Told.Said = if index < #all then Told.make("{line};", { line = line }) else line
        table.insert(lines, entry)
    end
    return Told.join(lines)
end

local function choose(actor: ServerPlayer?, name: string, who: string): Telling.Said
    if actor and not Ranks.has(actor, "map") then
        return Told.make("Your rank doesn't have the map power, which chooses the server's freedoms.")
    end
    local freedom = find(name)
    if not freedom then
        return Told.make("There's no freedom called {freedom}. Type freedom to see them.", { freedom = name })
    end
    local chosen, problem = pcall(Freedoms.set, name, who)
    if not chosen then
        return string.match(tostring(problem), ":%d+: (.*)$") or tostring(problem)
    end
    local line = `{whoText(who)} may {freedom.title} ({name})`
    local told = Told.make("{who} may {title} ({freedom})", { who = whoTold(who), title = freedom.title, freedom = name })
    AdminLog.record(`{AdminLog.who(actor)} chose: {line}`)
    AdminLog.publish(actor, `chose: {line}`)
    Telling.tellOtherStaff(Told.make("{by} chose: {line}.", { by = Actions.byWho(actor), line = told }), { actor })
    return Told.make("{line} now.", { line = told })
end

local function typed(caller: ServerPlayer?, words: { string }): Telling.Said
    if not words[1] then
        return list()
    end
    return choose(caller, words[1], words[2] or "everyone")
end

-- The spawn menu's Server tab asks us to choose, so its switches
-- go through the same check and log as the command. We say it's
-- handled even when the rank lacks the power, so the spawn menu
-- doesn't choose on its own.
type Choosing = { player: string, name: string, who: string, handled: boolean }

local Choosing: MessageDescriptor<Choosing> = Messages.define("spawn_menu:choose_freedom", {
    player = "string",
    name = "string",
    who = "string",
    handled = "boolean",
})

Messages.listen(Choosing, function(asked: Choosing)
    local chooser = Players.get(asked.player)
    if chooser then
        choose(chooser, asked.name, asked.who)
    end
    asked.handled = true
end)

return table.freeze({
    choose = choose,
    typed = typed,
})
