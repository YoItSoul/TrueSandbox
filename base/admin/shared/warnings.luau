--!strict

-- ============================================================
-- Admin: the words for warnings
-- ============================================================
-- A warning is a note on someone's account: what they did, who
-- warned them, and when. The warned player always sees it in a
-- card they have to close, so nobody can say they weren't told.
-- Admins see every warning in the menu. Kicking or banning after
-- enough warnings is off unless admin.toml's [warnings] says so.
-- ============================================================

-- To the warned player. count is how many warnings still count
-- (newer than forgetDays), kickAt and banAt are 0 when off.
export type Warned = {
    reason: string,
    by: string,
    when: string,
    count: number,
    kickAt: number,
    banAt: number,
    forgetDays: number,
}

local Warned: EventDescriptor<Warned> = Net.define("admin_warned", {
    reason = "string",
    by = "string",
    when = "string",
    count = "number",
    kickAt = "number",
    banAt = "number",
    forgetDays = "number",
})

-- The player closed the card: the warning is marked as seen, so
-- admins know it reached them.
local Seen: EventDescriptor<{ when: string }> = Net.define("admin_warning_seen", { when = "string" })

return table.freeze({ Warned = Warned, Seen = Seen })
