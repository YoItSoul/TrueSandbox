--!strict

-- ============================================================
-- What other mods tell soldiers
-- ============================================================
-- Soldiers listen for these messages (see the README and the
-- base-mod-contracts page). Each one's shape checks what arrives and
-- hands us players and entities themselves: a message that doesn't fit
-- is left out, and one line in the log names the mod that sent it.

-- "soldiers:spawn": a soldier to bring in, where it stands. tactic is
-- "friendly", "assault", "flanker", "sneaker", or "rifleman"; anything
-- else is an assault soldier. A friendly soldier follows leader, if
-- given. squad puts soldiers of the same side in a squad of their own,
-- instead of their side's.
export type SoldierSpawn = {
    x: number,
    y: number,
    z: number,
    tactic: string?,
    leader: ServerPlayer?,
    squad: string?,
    facing: number?,
    name: string?,
}

local SoldierSpawn: MessageDescriptor<SoldierSpawn> = Messages.define("soldiers:spawn", {
    x = "number",
    y = "number",
    z = "number",
    tactic = "string?",
    leader = "player?",
    squad = "string?",
    facing = "number?",
    name = "string?",
})

-- "soldiers:order": tells a soldier what to do. order is "follow"
-- (a friendly soldier follows player), "hold" (it holds where it
-- stands, or at x, y, z when given), or a tactic, which an enemy
-- soldier fights with from now on.
export type SoldierOrder = {
    entity: ServerEntity?,
    order: string,
    player: ServerPlayer?,
    x: number?,
    y: number?,
    z: number?,
}

local SoldierOrder: MessageDescriptor<SoldierOrder> = Messages.define("soldiers:order", {
    entity = "entity",
    order = "string",
    player = "player?",
    x = "number?",
    y = "number?",
    z = "number?",
})

return table.freeze({
    SoldierSpawn = SoldierSpawn,
    SoldierOrder = SoldierOrder,
})
