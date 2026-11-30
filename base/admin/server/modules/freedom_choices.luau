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

local function list(): string
    local lines: { string } = {}
    for _, freedom in Freedoms.all() do
        local locked = if freedom.lockReason then ` (off for now: {freedom.lockReason})` else ""
        table.insert(lines, `{freedom.name}: {whoText(freedom.who)} may {freedom.title}{locked}`)
    end
    return table.concat(lines, "; ")
end

local function choose(actor: ServerPlayer?, name: string, who: string): string
    if actor and not Ranks.has(actor, "map") then
        return "Your rank doesn't have the map power, which chooses the server's freedoms."
    end
    local freedom = find(name)
    if not freedom then
        return `There's no freedom called {name}. Type freedom to see them.`
    end
    local chosen, problem = pcall(Freedoms.set, name, who)
    if not chosen then
        return string.match(tostring(problem), ":%d+: (.*)$") or tostring(problem)
    end
    local line = `{whoText(who)} may {freedom.title} ({name})`
    AdminLog.record(`{AdminLog.who(actor)} chose: {line}`)
    AdminLog.publish(actor, `chose: {line}`)
    Telling.tellOtherStaff(`{Actions.byName(actor)} chose: {line}.`, { actor })
    return `{line} now.`
end

local function typed(caller: ServerPlayer?, words: { string }): string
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
