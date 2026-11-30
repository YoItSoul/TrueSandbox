--!strict

-- ============================================================
-- Admin: the public log, to a webhook
-- ============================================================
-- A host can have every line of the public admin log posted to a
-- webhook, like a Discord channel, so staff actions are seen outside
-- the game too. It's the same text players read: names, ranks, what
-- was done, never account ids or who reported whom.
--
-- The address is a secret, in mod-secrets.toml in the server folder,
-- never in admin.toml, since a webhook's address is its key:
--
--   [admin]
--   webhook = "https://discord.com/api/webhooks/1234/abcd"
--
-- and its website is allowed for this mod, in server.toml's [http]
-- (admin = ["discord.com"]) or the game's Mods that use the internet.
-- Without a webhook, nothing is sent.
--
-- Lines are gathered and sent together, at most one post every 2
-- seconds, each up to 1900 letters (Discord takes 2000); a burst
-- goes over the next few posts.
-- ============================================================

local SEND_EVERY_SECONDS = 2
local MOST_LETTERS = 1900
local MOST_WAITING = 500

local webhook = Http.secret("webhook")
local waiting: { string } = {}

local function queue(line: string)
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
    Http.post(address, { content = nextPost() })
end

Timers.every(SEND_EVERY_SECONDS, send)

return table.freeze({ queue = queue })
