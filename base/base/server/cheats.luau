--!strict

-- ============================================================
-- sv_cheats
-- ============================================================
-- Type `sv_cheats 1` in the console to allow cheats like `thirdperson`
-- for everyone on this server, and `sv_cheats 0` to stop them. Only the
-- host (the server's own console) and admins may change it. Every
-- player's game is told, in a value only that player sees
-- ("sv_cheats"), so a cheat on their side can check it.
-- ============================================================

local function tell(player: ServerPlayer, text: string)
    Messages.post("chat:tell", { matchId = player.matchId, text = text })
end

Permissions.define("sv_cheats", { description = "Turn cheats on or off for everyone (sv_cheats)", default = "admin" })

local cheats = false

local function share(player: ServerPlayer)
    player:setValue("sv_cheats", cheats, { visibleTo = "owner" })
end

Players.each(share)

Console.command("sv_cheats", { help = "sv_cheats 0 or 1: allow cheats like thirdperson for everyone, or stop them" }, function(caller, text)
    local wanted = string.match(text or "", "^%s*([01])%s*$")
    local function answer(line: string)
        if caller then
            tell(caller, line)
        else
            Log.info(line)
        end
    end
    if not wanted then
        answer(`sv_cheats is {if cheats then 1 else 0}. Type sv_cheats 1 or sv_cheats 0 to change it.`)
        return
    elseif caller and not caller:can("sv_cheats") then
        answer("Only the host or an admin can change sv_cheats.")
        return
    end
    cheats = wanted == "1"
    for _, player in Players.all() do
        share(player)
    end
    answer(if cheats then "sv_cheats 1: cheats are on for everyone." else "sv_cheats 0: cheats are off.")
end)
