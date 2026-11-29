--!strict

-- ============================================================
-- Admin: the commands for duty, staff powers, and the public log
-- ============================================================
--   duty [on or off]       go on duty, or off (modules/duty.luau)
--   noclip [player]        fly through walls, seen by everyone
--                          (on yourself, the freedom when the
--                          server lets you: modules/staff_powers)
--   god [player]           take no harm, seen by everyone
--   slay <player>          kill them on the spot
--   adminlog [page]        what staff did here, newest first, for
--                          everyone (and the page on the scoreboard)
--   silent <command>       a command without the line in chat, for
--                          ranks with the silent power
-- ============================================================

local CommandWords = require("./command_words")
local Duty = require("./duty")
local PublicLog = require("./public_log")
local Ranks = require("./ranks")
local Shared = require("../../shared/admin")
local LogShared = require("../../shared/accountability")
local StaffPowers = require("./staff_powers")

local LINES_IN_CHAT = 5

-- noclip and god on yourself, or on someone you name.
local function onSelfOr(power: "noclip" | "god"): (ServerPlayer?, { string }) -> string
    return function(caller: ServerPlayer?, words: { string }): string
        if not words[1] then
            if not caller then
                return `Name who: {power} <player>.`
            end
            return StaffPowers.asFreedom(caller, power) or StaffPowers.switch(caller, caller, power)
        end
        return CommandWords.onOne(caller, words, function(player)
            return StaffPowers.switch(caller, player, power)
        end)
    end
end

local function slay(caller: ServerPlayer?, words: { string }): string
    return CommandWords.onEach(caller, words, false, function(player)
        return StaffPowers.slay(caller, player)
    end)
end

-- The newest lines in chat, and the full page opened on their game.
local function adminLog(caller: ServerPlayer?, _words: { string }): string
    local lines = PublicLog.newest(caller, if caller then LINES_IN_CHAT else 20)
    if caller then
        Net.sendTo(LogShared.Open, caller, {})
    end
    if #lines == 0 then
        return "Nothing in the admin log yet."
    end
    return table.concat(lines, if caller then "; " else "\n")
end

local function mayBeSilent(caller: ServerPlayer?): string?
    if caller and not Ranks.has(caller, Shared.SILENT) then
        return "Your rank can't act silently. A host gives that with silent_ranks in admin.toml's [accountability]."
    end
    return nil
end

return table.freeze({
    duty = Duty.typed,
    noclip = onSelfOr("noclip"),
    god = onSelfOr("god"),
    slay = slay,
    adminLog = adminLog,
    mayBeSilent = mayBeSilent,
})
