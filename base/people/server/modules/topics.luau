--!strict

-- ============================================================
-- What other mods tell people
-- ============================================================
-- People listen for these messages (see the base-mod-contracts page).
-- Each one's shape checks what arrives and hands us players and
-- entities themselves: a message that doesn't fit is left out, and one
-- line in the log names the mod that sent it.

-- "people:spawn": someone to bring in, where they stand. Anything else
-- for role or personality counts as a civilian or a complier.
export type PeopleSpawn = {
    x: number,
    y: number,
    z: number,
    role: string?,
    personality: string?,
    armed: boolean?,
    facing: number?,
    morale: number?,
    fakes: boolean?,
    name: string?,
}

local PeopleSpawn: MessageDescriptor<PeopleSpawn> = Messages.define("people:spawn", {
    x = "number",
    y = "number",
    z = "number",
    role = "string?",
    personality = "string?",
    armed = "boolean?",
    facing = "number?",
    morale = "number?",
    fakes = "boolean?",
    name = "string?",
})

-- "doors:opened": a door swung open, and who opened it, if a player did.
export type DoorOpened = { door: ServerEntity?, player: ServerPlayer? }

local DoorOpened: MessageDescriptor<DoorOpened> = Messages.define("doors:opened", {
    door = "entity",
    player = "player?",
})

-- "compliance:yell": a player yelled at people to give up, from their eyes.
export type ComplianceYell = { player: ServerPlayer?, x: number, y: number, z: number }

local ComplianceYell: MessageDescriptor<ComplianceYell> = Messages.define("compliance:yell", {
    player = "player",
    x = "number",
    y = "number",
    z = "number",
})

-- "stun_grenade:bang": where a stun grenade went off, and who threw it.
export type StunGrenadeBang = { x: number, y: number, z: number, player: ServerPlayer? }

local StunGrenadeBang: MessageDescriptor<StunGrenadeBang> = Messages.define("stun_grenade:bang", {
    x = "number",
    y = "number",
    z = "number",
    player = "player?",
})

-- "less_lethal:hit": what a beanbag hit, and who fired it.
export type LessLethalHit = { entity: ServerEntity?, player: ServerPlayer? }

local LessLethalHit: MessageDescriptor<LessLethalHit> = Messages.define("less_lethal:hit", {
    entity = "entity",
    player = "player?",
})

return table.freeze({
    PeopleSpawn = PeopleSpawn,
    DoorOpened = DoorOpened,
    ComplianceYell = ComplianceYell,
    StunGrenadeBang = StunGrenadeBang,
    LessLethalHit = LessLethalHit,
})
