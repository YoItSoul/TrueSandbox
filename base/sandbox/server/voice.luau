--!strict

-- ============================================================
-- Voice
-- ============================================================
-- Voices carry only so far, so a busy server isn't one big room.
-- The host can let everyone, staff, or a role be heard everywhere
-- with the "Talk everywhere" switch on the spawn menu's Server tab,
-- or talk_everywhere in server.toml's [freedoms].
-- ============================================================

local TALK_EVERYWHERE = "talk_everywhere"

Voice.setReach("nearby")

Freedoms.define(TALK_EVERYWHERE, { title = "be heard everywhere, not only nearby", default = "nobody" })

Events.VoiceHearing:connect(function(hearing)
    if hearing.how ~= "nearby" then
        return
    end
    local ok, may = pcall(Permissions.has, hearing.speaker, `freedom:{TALK_EVERYWHERE}`, nil)
    if ok and may then
        hearing.how = "radio"
    end
end)
