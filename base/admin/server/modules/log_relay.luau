--!strict

-- ============================================================
-- Admin: the public log, to a webhook
-- ============================================================
-- A host can have every line of the public admin log posted to a
-- webhook, like a Discord channel, so staff actions are seen outside
-- the game too. It's the same text players read: names, ranks, what
-- was done, never account ids or who reported whom.
--
-- It's off until admin.toml turns it on:
--
--   [accountability]
--   webhook = true
--
-- The address is a secret, in mod-secrets.toml in the server folder,
-- never in admin.toml, since a webhook's address is its key:
--
--   [admin]
--   webhook = "https://discord.com/api/webhooks/1234/abcd"
--
-- and its website is allowed for this mod, in server.toml's [http]
-- (admin = ["discord.com"]) or the game's Mods that use the internet.
-- Until it's turned on, this file never touches the internet, so a
-- server without a webhook never asks for one.
--
-- When something's wrong, the host is told once in the server
-- window how to fix it: no address in mod-secrets.toml, or a post
-- that failed, like one to a website server.toml doesn't allow.
--
-- Lines are gathered and sent together, at most one post every 2
-- seconds, each up to 1900 letters (Discord takes 2000); a burst
-- goes over the next few posts.
-- ============================================================

local Ranks = require("./ranks")

local SEND_EVERY_SECONDS = 2
local MOST_LETTERS = 1900
local MOST_WAITING = 500

-- The secret is looked up the first time a line goes out with the
-- webhook on, not when the mod loads.
local webhook: HttpSecret? = nil
local hasLooked = false
local waiting: { string } = {}
local hasWarnedOfFailure = false

local NO_ADDRESS = "admin.toml has webhook = true, but mod-secrets.toml in the server folder has no webhook for the admin mod. "
    .. 'Add [admin] with webhook = "https://discord.com/api/webhooks/...", then restart. '
    .. "Help: truedocs.studioblack.dev/host/admins/#the-admin-log-everyone-reads"

local function queue(line: string)
    if not Ranks.accountability().webhook then
        return
    elseif not hasLooked then
        hasLooked = true
        webhook = Http.secret("webhook")
        if not webhook then
            Log.warn(NO_ADDRESS)
        end
    end
    if webhook and #waiting < MOST_WAITING then
        table.insert(waiting, line)
    end
end

-- As many waiting lines as fit in one post, oldest first.
local function nextPost(): string
    local taken: { string } = {}
    local letters = 0
    while #waiting > 0 do
        local line = string.sub(waiting[1], 1, MOST_LETTERS)
        if #taken > 0 and letters + #line + 1 > MOST_LETTERS then
            break
        end
        table.insert(taken, line)
        letters += #line + 1
        table.remove(waiting, 1)
    end
    return table.concat(taken, "\n")
end

local function send()
    local address = webhook
    if not address or #waiting == 0 then
        return
    end
    Http.post(address, { content = nextPost() }, function(response)
        if response.ok or hasWarnedOfFailure then
            return
        end
        hasWarnedOfFailure = true
        Log.warn(`The admin log couldn't be posted to the webhook: {response.problem or `the website answered {response.status}`}. `
            .. `If its website isn't allowed yet, add it to admin's list under [http] in server.toml, like admin = ["discord.com"], `
            .. "or allow it in the game's Mods that use the internet window, then restart.")
    end)
end

Timers.every(SEND_EVERY_SECONDS, send)

return table.freeze({ queue = queue })
