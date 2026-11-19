--!strict

-- ============================================================
-- Asking for a body
-- ============================================================
-- Messages stay on one side, so a client mod that wants you in
-- another body (the spawn menu's "Wear as your body") posts
--   Messages.post("base:wear", { item = "bodies:robot" })
-- and this passes it to the server (server/bodies.luau), which
-- decides. Its answer comes back as "base:wore" { item, worn,
-- reason } for whoever asked to show.
-- ============================================================

local Shared = require("../shared/base")

type WearRequest = { item: string }

local WearRequest: MessageDescriptor<WearRequest> =
    Messages.define("base:wear", { item = "string" })

Messages.listen(WearRequest, function(data: WearRequest)
    Net.send(Shared.Wear, { item = data.item })
end)

Net.listen(Shared.Wore, function(answer)
    Messages.post("base:wore", { item = answer.item, worn = answer.worn, reason = answer.reason })
end)
