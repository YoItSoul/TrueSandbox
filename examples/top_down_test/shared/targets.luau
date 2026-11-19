--!strict

-- ============================================================
-- What both sides agree on: the targets and their health
-- ============================================================
-- The server tells each player's game which entities are targets and
-- how healthy each is, whenever that changes. A player's game only
-- draws; the server decides every hit.
-- ============================================================

export type TargetState = { target: Entity, name: string, health: number, maxHealth: number }

local TargetChanged: EventDescriptor<TargetState> = Net.define("target_changed", {
    target = "entity",
    name = "string",
    health = "number",
    maxHealth = "number",
})

return table.freeze({
    TargetChanged = TargetChanged,
})
