--!strict

-- ============================================================
-- Admin: acting silently
-- ============================================================
-- "silent kick bea griefing" runs kick without the line in
-- everyone's chat. Only ranks with the silent power can (admin.toml:
-- silent_ranks in [accountability], or "silent" in a rank's powers),
-- and nobody has it to start with.
--
-- Silent is never secret:
--   * the admin log has the line, marked (silent),
--   * other staff on the server are told, marked (silent),
--   * the public admin log shows it too, marked (silent).
-- What it skips is only the chat line for everyone.
--
-- While a silent command runs, isOn says so, and the log and the
-- telling read it.
-- ============================================================

local depth = 0

local function isOn(): boolean
    return depth > 0
end

-- Runs action silently and gives back what it said.
local function during(action: () -> string): string
    depth += 1
    local ok, said = pcall(action)
    depth -= 1
    if not ok then
        error(said, 0)
    end
    return said
end

return table.freeze({ isOn = isOn, during = during })
