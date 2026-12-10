declare extern type ServerEntityBone extends EntityBone with
    read entity: ServerEntity
    read parent: ServerEntityBone?
    position: vector
    rotation: vector
    frozen: boolean
    function push(self, impulse: vector): ()
    function turn(self, axis: vector, degrees: number): ()
    -- Takes this bone and every bone under it off its parent, for good: the two pieces move
    -- apart, each drawn on its own (decision 0111). Does nothing to the first bone.
    function cut(self): ()
end

-- How reachLimb bends a limb: toward pole (a point the knee or elbow points at) or in the plane it
-- bends in now, and frozen freezes (or frees) the limb's three bones.
export type ReachLimbOptions = {
    read pole: vector?,
    read frozen: boolean?,
}

-- How setPose applies a pose: mirrored swaps left and right, and frozen freezes (or frees) every
-- bone once it's posed.
export type PoseOptions = {
    read mirrored: boolean?,
    read frozen: boolean?,
}

declare extern type ServerEntity extends Entity with
    position: vector
    rotation: vector
    velocity: vector
    frozen: boolean
    ghost: boolean
    model: string
    color: Color?
    scorch: number -- experimental
    enginePower: number -- experimental
    engineOn: boolean -- experimental
    material: MaterialPreset?
    owner: ServerPlayer?
    read soft: SoftSettings?
    write soft: SoftSettings | boolean | nil
    camera: CameraLens?
    read light: EntityLight?
    write light: EntityLightOptions?
    mass: number
    buoyancy: number
    spin: vector -- experimental
    damping: number -- experimental
    spinDamping: number -- experimental
    gravityScale: number -- experimental
    friction: number -- experimental
    bounce: number -- experimental
    sleeping: boolean -- experimental
    read centerOfMass: vector -- experimental
    read controls: DriveControls? -- experimental
    upright: number -- experimental
    collisionGroup: string? -- experimental
    usable: boolean
    useText: string?
    read used: Signal<ServerPlayer>
    function allows(self, player: ServerPlayer): boolean
    function destroy(self): ()
    function addTag(self, tag: string): ()
    function removeTag(self, tag: string): ()
    function push(self, impulse: vector, at: vector?): ()
    function applyForce(self, force: vector, at: vector?): () -- experimental
    function applyTorque(self, torque: vector): () -- experimental
    function fadeOut(self, seconds: number, options: FadeOptions?): ()
    function setHighlight(self, options: ServerHighlightOptions?): () -- experimental
    function getHighlight(self): ServerHighlightOptions? -- experimental
    function showTo(self, player: ServerPlayer): () -- experimental
    function hideFrom(self, player: ServerPlayer): () -- experimental
    function drive(self, controls: DriveControls): ()
    function setWheelFlat(self, wheel: number, isFlat: boolean): () -- experimental
    function setWheelTyre(self, wheel: number, tyre: VehicleTyre): () -- experimental
    function setLights(self, lights: { [string]: boolean | { number } | LightFlash }): () -- experimental
    function setLightBroken(self, name: string, broken: boolean?): () -- experimental
    function turn(self, axis: vector, degrees: number): ()
    read seats: { Seat<Person> }
    write seats: { SeatDefinition }?
    read seatTaken: Signal<Person, number>
    read seatFreed: Signal<Person, number>
    read attachedTo: (ServerEntity | ServerPlayer | Character)?
    function attachTo(self, target: Entity | Character, options: AttachOptions?): ()
    function detach(self): ()
    function setValue(self, key: string, value: (JsonValue | Entity)?, options: ValueOptions?): ()
    function getEntity(self, key: string): ServerEntity?
    read bones: { ServerEntityBone }
    function getBone(self, name: string): ServerEntityBone?
    function setPose(self, pose: Pose, options: PoseOptions?): ()
    function reachLimb(self, bone: string, target: vector, options: ReachLimbOptions?): ()
    function setBoneScales(self, scales: { [string]: number }): ()
    function setShapes(self, shapes: { [string]: number }): ()
    function setPart(self, part: string, choice: string): ()
    function setPartColor(self, part: string, color: Color?): ()
    function removeValue(self, key: string): ()
end

declare extern type ServerWeapon extends Weapon with
    ammo: number
    reserveAmmo: number
end

export type ServerWeaponSlots = {
    read primary: ServerWeapon?,
    read secondary: ServerWeapon?,
    read melee: ServerWeapon?,
}

export type BodyPart = "head" | "neck" | "chest" | "stomach" | "arm" | "hand" | "leg" | "foot"

-- A hit on a player, before it lands: Events.PlayerHit handlers can change damage.
export type PlayerHit = {
    read target: ServerPlayer,
    read attacker: Person?,
    read inflictor: ServerEntity?,
    read weapon: ServerWeapon?,
    read bodyPart: BodyPart,
    read point: vector,
    read direction: vector,
    read kind: DamageKind,
    damage: number,
}

export type Hit = PlayerHit -- deprecated: use PlayerHit

export type CharacterHit = { -- experimental
    read target: Character,
    read attacker: Person?,
    read inflictor: ServerEntity?,
    read weapon: ServerWeapon?,
    read bodyPart: BodyPart,
    read point: vector,
    read direction: vector,
    read kind: DamageKind,
    damage: number,
}

-- A hit on an entity, after it landed: Events.EntityHit only tells, so every field is read-only.
export type EntityHit = {
    read entity: ServerEntity,
    read attacker: Person?,
    read inflictor: ServerEntity?,
    read weapon: ServerWeapon?,
    read point: vector,
    read direction: vector,
    read kind: DamageKind,
    read damage: number,
    read wheel: number?, -- experimental
}

-- Which sort of damage: the game's own kinds are "bullet", "projectile",
-- "explosion", "melee", "prop", "fire", "fall", "poison", "crush",
-- "drown", "void", and "other"; a mod's own (Damage.defineKind) are named
-- "mod_id:name".
export type DamageKind = string
export type HitKind = DamageKind -- deprecated: use DamageKind

-- A kind of damage, as Damage.defineKind and Damage.kinds give it. mod is nil for the game's own.
export type DamageKindDescriptor = {
    read name: DamageKind,
    read mod: string?,
}

export type DamageOptions = {
    read attacker: Person?,
    read inflictor: ServerEntity?,
    read kind: (DamageKind | DamageKindDescriptor)?,
    read direction: vector?,
    read bodyPart: BodyPart?,
}

export type PropDamageSettings = {
    read enabled: boolean?,
    read minEnergy: number?,
    read energyPerDamage: number?,
    read sharpMultiplier: number?,
}

export type RagdollSettings = {
    read enabled: boolean?,
    read maxCount: number?,
    read push: number?,
    read cuts: boolean?,
}

export type BloodSettings = {
    read enabled: boolean?,
    read style: ("blood" | "paint")?,
    read splatter: string?,
    read drops: string?,
    read reach: number?,
}

export type CurrentBlood = {
    read enabled: boolean,
    read style: "blood" | "paint",
    read splatter: string,
    read drops: string,
    read reach: number,
}

export type CurrentRagdolls = {
    read enabled: boolean,
    read maxCount: number,
    read push: number,
    read cuts: boolean,
}

export type CurrentPropDamage = {
    read enabled: boolean,
    read minEnergy: number,
    read energyPerDamage: number,
    read sharpMultiplier: number,
}

export type ExplosionOptions = {
    read position: vector,
    read preset: ("frag" | "rocket" | "bomb")?,
    read radius: number?,
    read damage: number?,
    read push: number?,
    read owner: Person?,
    read throughWalls: boolean?,
    read effect: (string | false)?,
    read effectScale: number?,
    read sound: (string | false)?,
}

export type SpawnRequest = {
    read player: Person,
    read item: SpawnItem,
    read isRestore: boolean,
    allowed: boolean,
    reason: string?,
}

-- A player asking to sit in a seat or to move to another (use on something with use seats, or
-- player:changeSeat). from is the seat they're in now, when they're changing seats. Set allowed to
-- false to refuse, and reason to say why: the player is told it, and "" refuses without a word.
export type SeatRequest = {
    read player: ServerPlayer,
    read entity: ServerEntity,
    read seat: number,
    read from: number?,
    read drives: boolean,
    allowed: boolean,
    reason: string?,
}

export type GiveWeaponOptions = {
    read attachments: { read [string]: AttachmentDescriptor | string }?,
    read draw: boolean?,
}

--- Events.PlayerLanded: who landed, how fast they were coming down, how far they fell, and
--- where their feet touched down.
export type PlayerLanding = { -- experimental
    read player: ServerPlayer, -- experimental
    read speed: number, -- experimental
    read height: number, -- experimental
    read position: vector, -- experimental
}

--- How two sides get on (Characters.setRelation).
export type CharacterRelation = "enemy" | "neutral" | "friend" -- experimental

--- How a character noticed someone: it saw them, heard them, or its squad told it.
export type NoticeSense = "sight" | "sound" | "squad" -- experimental

--- Events.CharacterNoticed: the character, who it noticed, how, and where they were.
export type CharacterNotice = { -- experimental
    read character: Character, -- experimental
    read target: ServerPlayer | Character, -- experimental
    read sense: NoticeSense, -- experimental
    read position: vector, -- experimental
}

--- Events.CharacterLostTrack: the character, who it forgot, and where it last knew them to be.
export type CharacterLostTrack = { -- experimental
    read character: Character, -- experimental
    read target: ServerPlayer | Character, -- experimental
    read position: vector, -- experimental
}

--- What a character remembers of someone (character:memoryOf): where it last knew them to be, how
--- many seconds ago that was, and whether it sees them now.
export type CharacterMemory = { -- experimental
    read position: vector, -- experimental
    read secondsSinceSeen: number, -- experimental
    read isInSight: boolean, -- experimental
}

declare extern type Character with -- experimental
    read name: string -- experimental
    side: string -- experimental
    squad: string? -- experimental
    hearingRange: number -- experimental
    notices: "enemies" | "everyone" | "nobody" -- experimental
    memorySeconds: number -- experimental
    function relationTo(self, target: ServerPlayer | Character): CharacterRelation -- experimental
    function memoryOf(self, target: ServerPlayer | Character): CharacterMemory? -- experimental
    function knownTargets(self): { ServerPlayer | Character } -- experimental
    function setHighlight(self, options: ServerHighlightOptions?): () -- experimental
    function getHighlight(self): ServerHighlightOptions? -- experimental
    function fadeOut(self, seconds: number, options: FadeOptions?): () -- experimental
    health: number -- experimental
    maxHealth: number -- experimental
    read isAlive: boolean -- experimental
    read isMoving: boolean -- experimental
    read isClimbing: boolean -- experimental
    read destination: vector? -- experimental
    read animation: string? -- experimental, deprecated: use Animation.playing(character)
    read lookDirection: vector -- experimental
    read eyePosition: vector -- experimental
    read entity: ServerEntity -- experimental
    read inventory: { ServerWeapon } -- experimental
    read activeWeapon: ServerWeapon? -- experimental
    triggerDown: boolean -- experimental
    aiming: boolean -- experimental
    position: vector -- experimental
    turnSpeed: number -- experimental
    viewAngle: number -- experimental
    sightRange: number -- experimental
    walkSpeed: number -- experimental
    runSpeed: number -- experimental
    crouchSpeed: number -- experimental
    jumpHeight: number -- experimental
    swimSpeed: number -- experimental
    jumps: boolean -- experimental
    scale: number -- experimental
    crouching: boolean -- experimental
    moveMode: string? -- experimental
    body: string? -- experimental
    read parts: { read [string]: string } -- experimental
    read partColors: { read [string]: Color } -- experimental
    function setPart(self, part: string, choice: string): () -- experimental
    function setPartColor(self, part: string, color: Color?): () -- experimental
    read worn: { string } -- experimental
    function wear(self, model: string): () -- experimental
    function takeOff(self, model: string): () -- experimental
    hoverHeight: number? -- experimental
    function moveTo(self, destination: vector, options: { read run: boolean? }?): boolean -- experimental
    function stopMoving(self): () -- experimental
    function canSee(self, target: ServerPlayer | Character | ServerEntity | vector): boolean -- experimental
    function playAnimation(self, clip: string, options: { read speed: number? }?): () -- experimental, deprecated: use Animation.play(character, clip, options)
    function stopAnimation(self): () -- experimental, deprecated: use Animation.stop(character, { layer = 0 })
    function setPose(self, turns: Pose?): () -- experimental
    function lookAt(self, point: vector?): () -- experimental
    function pointPosition(self, name: string): vector -- experimental
    function sit(self, vehicle: Entity, seat: (number | vector)?, options: SitOptions?): boolean -- experimental
    function stand(self): () -- experimental
    function damage(self, amount: number): () -- experimental
    function heal(self, amount: number): () -- experimental
    function kill(self): () -- experimental
    function destroy(self): () -- experimental
    function isValid(self): boolean -- experimental
    function giveWeapon(self, weapon: WeaponDescriptor | string, options: GiveWeaponOptions?): ServerWeapon -- experimental
    function weaponsIn(self, slot: WeaponSlot): { ServerWeapon } -- experimental
    function hasWeapon(self, weapon: ServerWeapon | WeaponDescriptor | string): boolean -- experimental
    function removeWeapon(self, weapon: ServerWeapon | WeaponDescriptor | string | WeaponInSlot): () -- experimental
    function equip(self, weapon: ServerWeapon | WeaponDescriptor | string | WeaponInSlot): () -- experimental
    function quickSwitch(self, weapon: ServerWeapon | WeaponDescriptor | string | WeaponInSlot): () -- experimental
    function reload(self): () -- experimental
    function toWorld(self, localPoint: vector): vector -- experimental
    function toLocal(self, worldPoint: vector): vector -- experimental
    function toWorldDirection(self, localDirection: vector): vector -- experimental
    function toLocalDirection(self, worldDirection: vector): vector -- experimental
end

export type CharacterOptions = {
    read name: string?,
    read health: number?,
    read model: string?,
    read simple: boolean?,
    read scale: number?,
    read hoverHeight: number?, -- experimental
}

declare Characters: { -- experimental
    spawn: (position: vector, options: CharacterOptions?) -> Character, -- experimental
    all: () -> { Character }, -- experimental
    setRelation: (sideA: string, sideB: string, relation: CharacterRelation) -> (), -- experimental
    getRelation: (sideA: string, sideB: string) -> CharacterRelation, -- experimental
    makeNoise: (position: vector, range: number, source: (ServerPlayer | Character)?) -> (), -- experimental
} -- experimental

--- How Animation.play plays a clip (decision 0062). layer goes from 0 to 7, drawn in order over the
--- body's own moves, 0 first. blendSeconds is the seconds it takes over from what the layer played before
--- (0.2). speed goes from 0 (held) to 10. looping says whether it goes round (the clip's own setting
--- by default). weight goes from 0 to 1. startSeconds is how far into the clip it starts. bones limits it to those
--- bones and every bone under them, each by the body's own name or the humanoid's (Chest,
--- LeftUpperArm), so one mask means the same on every humanoid body. rootMotion carries a character or bot along with the clip's own
--- travel (not a player or a ragdoll); without it the clip plays in place. markers are names and seconds into the clip that
--- markerReached fires at, besides the clip's own. additive adds the clip's change from its first
--- frame onto what the layers under it play, for breathing, recoil, and leaning, instead of
--- replacing it. mirrored plays it left for right. A clip named "mod_id:clip" comes from that mod's
--- animation packs (assets/animations.toml) and plays on any body with the same bone names, or,
--- when its pack names the rig it was made on, on any humanoid body (decision 0087).
export type AnimationPlayOptions = { -- experimental
    read layer: number?, -- experimental
    read blendSeconds: number?, -- experimental
    read speed: number?, -- experimental
    read looping: boolean?, -- experimental
    read weight: number?, -- experimental
    read startSeconds: number?, -- experimental
    read bones: { string }?, -- experimental
    read rootMotion: boolean?, -- experimental
    read markers: { read [string]: number }?, -- experimental
    read additive: boolean?, -- experimental
    read mirrored: boolean?, -- experimental
}

--- Which layer Animation.stop stops (every layer without one), and how many seconds it blends out.
export type AnimationStopOptions = { -- experimental
    read layer: number?, -- experimental
    read blendSeconds: number?, -- experimental
}

--- A clip a body can play (Animation.clips): its name, its duration in seconds, whether it goes round
--- by itself, and its markers, by name, in seconds into the clip.
export type AnimationClip = { -- experimental
    read name: string, -- experimental
    read duration: number, -- experimental
    read isLooping: boolean, -- experimental
    read markers: { read [string]: number }, -- experimental
}

--- One clip playing on one layer of a person (Animation.play). Its time follows the server's fixed
--- tick, the same on every player's game. Change its speed, time, and weight while it plays. Once
--- it's stopped or another clip takes its layer, isPlaying is false, and only isPlaying and its
--- signals can be read. A clip that doesn't loop holds its last frame until it's stopped.
declare extern type AnimationTrack with -- experimental
    read clip: string -- experimental
    read layer: number -- experimental
    read duration: number -- experimental
    read isLooping: boolean -- experimental
    read isPlaying: boolean -- experimental
    read hasEnded: boolean -- experimental
    time: number -- experimental
    speed: number -- experimental
    weight: number -- experimental
    read markerReached: Signal<string> -- experimental
    read ended: Signal<> -- experimental
    function stop(self, blendSeconds: number?): () -- experimental
end

--- How Animation.turnHead turns a head: how much (0 to 1), how fast in degrees a second, whether the
--- neck and chest turn too, and which bone is the head on a rig that isn't humanoid.
export type TurnHeadOptions = { -- experimental
    read weight: number?, -- experimental
    read turnSpeed: number?, -- experimental
    read chest: boolean?, -- experimental
    read bone: string?, -- experimental
}

--- A thing for Animation.reach to put a hand on, and one of its named points (Models.points).
export type ReachTarget = { -- experimental
    read entity: Entity | Person, -- experimental
    read point: string?, -- experimental
}

--- How Animation.reach bends an arm: how much (0 to 1), and which bone is the hand on a rig that
--- isn't humanoid.
export type ReachOptions = { -- experimental
    read weight: number?, -- experimental
    read bone: string?, -- experimental
}

--- How a person's feet are put on the ground (Animation.setFootPlacement): on (true, the default)
--- or off, and how far a foot may be lifted to the ground above it and the body lowered to the
--- ground below it, in meters.
export type FootPlacementOptions = { -- experimental
    read on: boolean?, -- experimental
    read mostLift: number?, -- experimental
    read mostDrop: number?, -- experimental
}

--- Animation on the server: what people and ragdolls play. A ragdoll's clips pose its bones on the
--- server every tick and hold them frozen; its bones reach players' games as any ragdoll's do
--- (decision 0110). rigOf says which rig a body or model is on (nil when it isn't humanoid).
--- setMoves puts moves that Animation.defineMoves named on one person, so a zombie walks on its own
--- clips while players keep theirs, and nil takes them off; movesOf names them, or nil.
declare Animation: SharedAnimation & { -- experimental
    play: (target: Person | ServerEntity, clip: string, options: AnimationPlayOptions?) -> AnimationTrack, -- experimental
    stop: (target: Person | ServerEntity, options: AnimationStopOptions?) -> (), -- experimental
    clips: (target: Person | ServerEntity | string) -> { AnimationClip }, -- experimental
    playing: (target: Person | ServerEntity) -> { AnimationTrack }, -- experimental
    rigOf: (target: Person | ServerEntity | string) -> AnimationRig?, -- experimental
    turnHead: (person: Person, target: (vector | Entity | Person)?, options: TurnHeadOptions?) -> (), -- experimental
    aimEyes: (target: Person | ServerEntity, at: (vector | Entity | Person)?) -> (), -- experimental
    setShapes: (person: Person, shapes: { [string]: number }?) -> (), -- experimental
    reach: (person: Person, limb: "left" | "right" | "leftFoot" | "rightFoot", target: (vector | Entity | Person | ReachTarget | false)?, options: ReachOptions?) -> (), -- experimental
    setFootPlacement: (person: Person, options: FootPlacementOptions?) -> (), -- experimental
    setMoves: (person: Person, moves: string?) -> (), -- experimental
    movesOf: (person: Person) -> string?, -- experimental
} -- experimental

-- How a game mode says a player sees, while positions are kept secret: everyone within radius
-- of their character, and sightlines from their character plus from (where the mode's camera
-- looks from) instead of from their eyes.
export type PlayerSight = {
    read radius: number?,
    read from: vector?,
}

export type BotOptions = {
    read name: string?,
    read accountId: string?, -- experimental
}

declare extern type ServerPlayer extends Player with
    read isUsing: boolean
    side: string -- experimental
    -- A bot (Players.addBot) is driven by setting these. A player's own game sends theirs, so
    -- setting them on a player who isn't a bot is an error.
    moveInput: MoveInput
    lookDirection: vector
    triggerDown: boolean
    aiming: boolean
    using: boolean
    sight: PlayerSight?
    read isHost: boolean
    read isAdmin: boolean -- deprecated: use isHost
    read accountId: string?
    voiceMuted: boolean
    noclip: boolean
    god: boolean
    staffPowersShown: boolean
    read watching: ServerPlayer?
    read pingSeconds: number
    read ping: number -- deprecated: use pingSeconds
    health: number
    maxHealth: number
    walkSpeed: number
    lean: number
    runSpeed: number
    crouchSpeed: number
    jumpHeight: number
    swimSpeed: number
    moveMode: string? -- experimental
    body: string?
    read parts: { read [string]: string }
    read partColors: { read [string]: Color }
    function setPart(self, part: string, choice: string): ()
    function setPartColor(self, part: string, color: Color?): ()
    read worn: { string } -- experimental
    function wear(self, model: string): () -- experimental
    function takeOff(self, model: string): () -- experimental
    bodyAnchor: ServerEntity?
    read weapons: ServerWeaponSlots -- deprecated: use inventory or weaponsIn(slot)
    read inventory: { ServerWeapon }
    read activeWeapon: ServerWeapon?
    -- true puts the weapon in hand away and keeps every weapon away: no firing, reloading, or
    -- changing weapons. false brings back the one that was out.
    weaponsAway: boolean
    -- false keeps the mouse wheel and the next and previous weapon keys from changing weapons, so
    -- a tool can use them. Slot keys still work.
    switchesWeapons: boolean -- experimental
    function weaponsIn(self, slot: WeaponSlot): { ServerWeapon }
    function setValue(self, key: string, value: (JsonValue | Entity)?, options: ValueOptions?): ()
    function getEntity(self, key: string): ServerEntity?
    function removeValue(self, key: string): ()
    function giveWeapon(self, weapon: WeaponDescriptor | string, options: GiveWeaponOptions?): ServerWeapon
    function removeWeapon(self, weapon: ServerWeapon | WeaponDescriptor | string | WeaponInSlot): ()
    function equip(self, weapon: ServerWeapon | WeaponDescriptor | string | WeaponInSlot): ()
    function quickSwitch(self, weapon: ServerWeapon | WeaponDescriptor | string | WeaponInSlot): ()
    function reload(self): ()
    read held: ServerEntity?
    holdDistance: number? -- how far in front the held object is, in meters; nil when nothing is held
    turningHeld: boolean
    turnStep: number? -- degrees a kept-facing held object's angles round to; nil turns it freely
    function grab(self, entity: Entity, options: GrabOptions?): boolean
    function release(self): ServerEntity?
    function throw(self, options: PlayerThrowOptions?): ServerEntity?
    function damage(self, amount: number, options: DamageOptions?): ()
    function heal(self, amount: number): ()
    function kill(self): ()
    function respawn(self, options: RespawnOptions?): ()
    function teleport(self, position: vector, options: TeleportOptions?): ()
    -- Throws the player's aim like a gun's recoil, then eases it back. Not kick(), which
    -- removes them from the server.
    function kickView(self, recoil: RecoilSettings): () -- experimental
    function revealDeath(self): ()
    function showPositionTo(self, viewers: { ServerPlayer }): ()
    function limit(self, name: string | LimitDescriptor): number -- experimental
    function setHighlight(self, options: ServerHighlightOptions?): () -- experimental
    function getHighlight(self): ServerHighlightOptions? -- experimental
    function spectate(self, target: ServerPlayer?): ()
    function stopSpectating(self): ()
    function moveTo(self, position: vector): boolean
    function stopMoving(self): ()
    function sit(self, vehicle: Entity, seat: (number | vector)?, options: SitOptions?): boolean
    function stand(self): ()
    -- Moves this player to another seat of what they sit in, asking Events.SeatRequested first.
    -- False when it's taken, doesn't exist, or a mod refused (the player is told why).
    function changeSeat(self, seat: number): boolean
    function kick(self, reason: string?): ()
    function ban(self, reason: string, options: BanOptions?): ()
    function shareWith(self, other: ServerPlayer): ()
    function stopSharingWith(self, other: ServerPlayer): ()
    function share(self, other: ServerPlayer, isShared: boolean): () -- deprecated: use shareWith or stopSharingWith
    function isSharingWith(self, other: ServerPlayer): boolean
    -- Whether this player's rank is above the target's. Roles never change it.
    function outranks(self, target: ServerPlayer): boolean
    -- Turns a freedom on for this player, or gives back false and the reason when the server
    -- doesn't let them. stopUsingFreedom always works.
    function useFreedom(self, freedom: string): (boolean, string?)
    function stopUsingFreedom(self, freedom: string): ()
end

--- A highlight on the server (setHighlight): HighlightOptions, and viewers, the players who see
--- it (everyone when it's left out).
export type ServerHighlightOptions = HighlightOptions & { -- experimental
    read viewers: { ServerPlayer }?, -- experimental
}

--- A mark on the ground from the server (Decals.add): DecalOptions, and viewers, the players who see
--- it (everyone when it's left out, nobody with {}).
export type ServerDecalOptions = DecalOptions & { -- experimental
    read viewers: { ServerPlayer }?, -- experimental
}

--- Mod shaders on the server: useShader draws an entity with one, for every player, setParameter
--- changes one of its uniforms (or a preset's parameter) for every player, and shaders lists the
--- ones mods shipped.
declare Materials: { -- experimental
    useShader: (entity: ServerEntity, shader: string?, parameters: ShaderParameters?) -> (), -- experimental
    setParameter: (entity: ServerEntity, name: string, value: number | boolean | vector | Color | string) -> (), -- experimental
    shaders: () -> { string }, -- experimental
} -- experimental

--- Marks on the ground, like where an attack will land.
--- A mark the server made: showTo and hideFrom change who sees one made with viewers.
declare extern type ServerDecal extends Decal with -- experimental
    function showTo(self, player: ServerPlayer): () -- experimental
    function hideFrom(self, player: ServerPlayer): () -- experimental
end

declare Decals: { -- experimental
    add: (options: ServerDecalOptions) -> ServerDecal, -- experimental
} -- experimental

-- A player or a character. Characters are experimental: code that takes a Person keeps working,
-- but what a Character has may still change.
export type Person = ServerPlayer | Character

declare extern type ServerJoint extends Joint with
    length: number?
    strength: number?
    motor: HingeMotor?
    read load: number?
    function destroy(self): ()
end

export type JointBreakReason = "overload" | "explosion" | "removed"

export type JointBreak = {
    read joint: ServerJoint,
    read kind: JointKind,
    read first: ServerEntity,
    read second: ServerEntity,
    read firstBone: ServerEntityBone?,
    read secondBone: ServerEntityBone?,
    read position: vector,
    read reason: JointBreakReason,
}

export type EntitySpawnOptions = {
    read rotation: vector?,
    read tags: { string }?,
    read frozen: boolean?,
    read owner: ServerPlayer?,
    read ghost: boolean?,
    read ragdoll: boolean?,
    read parts: { read [string]: string }?,
    read partColors: { read [string]: Color }?,
    read values: { read [string]: JsonValue | Entity }?,
    read camera: CameraLens?,
    read viewers: { ServerPlayer }?, -- experimental
}

export type SavedValue = {
    read value: JsonValue,
    read visibleTo: ("server" | "owner" | "everyone")?,
}

export type SavedEntity = {
    read model: string,
    read position: { number },
    read rotation: { number }?,
    read frozen: boolean?,
    read velocity: { number }?,
    read spin: { number }?,
    read mass: number?,
    read buoyancy: number?,
    read color: Color?,
    read material: MaterialPreset?,
    read soft: SoftSettings?,
    read tags: { string }?,
    read kind: string?,
    read light: EntityLight?,
    read collisionGroup: string?,
    read usable: boolean?,
    read useText: string?,
    read values: { read [string]: SavedValue }?,
    read seats: { SavedSeat }?,
    read flatWheels: { boolean }?, -- experimental, deprecated: use tyres
    read tyres: { VehicleTyre }?, -- experimental
    read lights: { [string]: VehicleLightState }?, -- experimental
    read scorch: number?, -- experimental
    read enginePower: number?, -- experimental
    read engineOn: boolean?, -- experimental
    read owner: string?,
    read ragdoll: boolean?,
    read bones: { SavedBone }?,
    read parts: { read [string]: string }?,
    read partColors: { read [string]: Color }?,
    read shapes: { read [string]: number }?,
    read boneScales: { read [string]: number }?,
    read camera: CameraLens?,
    read damping: number?, -- experimental
    read spinDamping: number?, -- experimental
    read gravityScale: number?, -- experimental
    read friction: number?, -- experimental
    read bounce: number?, -- experimental
    read upright: number?, -- experimental
}

-- A ragdoll's bone in a save: where it is and how it's turned, from the ragdoll's own position
-- and rotation (its first bone's).
export type SavedBone = {
    read name: string,
    read position: { number },
    read rotation: { number },
    read frozen: boolean?,
}

export type SavedSeat = {
    read position: { number },
    read facing: number?,
    read exits: { { number } }?,
    read drives: boolean?,
    read usable: boolean?,
    read pose: string?,
}

export type SavedJoint = {
    read kind: JointKind,
    read first: number,
    read second: number,
    read firstBone: string?,
    read secondBone: string?,
    read strength: number?,
    read length: number?,
    read axis: { number }?,
    read point: { number }?,
    read tension: number?,
    read collide: boolean?,
    read over: number?,
    read firstTie: { number }?,
    read secondTie: { number }?,
    read motorSpeed: number?,
    read motorTorque: number?,
    read motorAngle: number?,
    read angle: number?, -- experimental
    read swing: number?, -- experimental
    read twist: number?, -- experimental
    read min: number?, -- experimental
    read max: number?, -- experimental
    read stiffness: number?, -- experimental
    read damping: number?, -- experimental
}

export type SavedAttachment = {
    read thing: number,
    read target: number,
    read offset: { number },
    read rotation: { number },
    read scale: number?,
    read collide: boolean?,
}

export type SavedEntities = {
    read format: "true_sandbox.entities",
    read version: number,
    read origin: { number },
    read entities: { SavedEntity },
    read joints: { SavedJoint }?,
    read attachments: { SavedAttachment }?,
}

export type EntitySaveOptions = {
    read origin: vector?,
    read owners: boolean?,
}

export type EntityRestoreOptions = {
    read position: vector?,
    read rotation: vector?,
    read owner: ServerPlayer?,
    read owners: boolean?,
    read values: (boolean | { string })?,
    read skipMissing: boolean?,
    read freshGroups: boolean?,
}

export type RestoredEntities = {
    read entities: { ServerEntity },
    read skipped: number,
    read problem: string?,
}

export type UndoDefinition = {
    read text: string,
    read action: string?,
    read undo: () -> (),
    read entities: { read Entity }?,
    read joints: { read Joint }?,
}

declare Undo: {
    add: (player: ServerPlayer, entry: UndoDefinition) -> Connection,
    undoLast: (player: ServerPlayer) -> boolean,
    entriesOf: (player: Player) -> { UndoEntry },
}

-- What Entities.onAllows is asked: may player grab, tool, or remove entity? isAllowedByDefault
-- is the game's own answer: their own things, things shared with them, things nobody owns, and
-- anything for the host. People and things tagged "map" are never asked about: always no.
export type AllowsCheck = {
    read player: ServerPlayer,
    read entity: ServerEntity,
    read isAllowedByDefault: boolean,
}

--- Where one entity touched another (an EntityDefinition's touched): the point and the normal of
--- the touch, in the world, and how fast they met, in meters a second.
export type EntityContact = { -- experimental
    read point: vector, -- experimental
    read normal: vector, -- experimental
    read speed: number, -- experimental
}

--- A kind of entity on the server (Entities.define): its model, the values each new one starts with
--- (shown lists those everyone sees and ownerSees those only its owner sees; the rest only the
--- server sees), the tags, frozen, usable, and useText each spawns with, and what it does. Each hook
--- takes the entity first: onSpawned after it's spawned or restored, or when the mod defines the
--- kind again after reloading; onStep each tick, or every stepSeconds (0 to 60); onTouched
--- when it starts touching another entity or a person, and onParted when it stops (or the other
--- is removed); onHit when it's damaged; onUsed when a player uses it; and onRemoved once it's
--- gone.
export type EntityDefinition = { -- experimental
    read model: string, -- experimental
    read values: { read [string]: JsonValue }?, -- experimental
    read shown: { string }?, -- experimental
    read ownerSees: { string }?, -- experimental
    read tags: { string }?, -- experimental
    read frozen: boolean?, -- experimental
    read usable: boolean?, -- experimental
    read useText: string?, -- experimental
    read stepSeconds: number?, -- experimental
    read onSpawned: ((entity: ServerEntity) -> ())?, -- experimental
    read onStep: ((entity: ServerEntity, seconds: number) -> ())?, -- experimental
    read onTouched: ((entity: ServerEntity, other: ServerEntity | Person, contact: EntityContact) -> ())?, -- experimental
    read onParted: ((entity: ServerEntity, other: Entity | Person) -> ())?, -- experimental
    read onHit: ((entity: ServerEntity, hit: EntityHit) -> ())?, -- experimental
    read onUsed: ((entity: ServerEntity, player: ServerPlayer) -> ())?, -- experimental
    read onRemoved: ((entity: Entity) -> ())?, -- experimental
}

--- A kind of entity Entities.define made: its full name, like "my_mod:balloon", spawn to make one
--- (taking the same options as Entities.spawn), and all to list those in the world.
export type EntityKind = { -- experimental
    read name: string, -- experimental
    spawn: (self: EntityKind, position: vector, options: EntitySpawnOptions?) -> ServerEntity, -- experimental
    all: (self: EntityKind) -> { ServerEntity }, -- experimental
}

--- One thing a tool caught (Tools.use): the entity, or nil for the world, the point and the
--- surface's normal where it was caught, and the ragdoll's bone it hit, if any.
export type ToolCatch = { -- experimental
    read entity: ServerEntity?, -- experimental
    read point: vector, -- experimental
    read normal: vector, -- experimental
    read bone: string?, -- experimental
}

--- A use of a tool a game mode may refuse (Tools.onCheck).
export type ToolCheck = { -- experimental
    read player: ServerPlayer, -- experimental
    read tool: string, -- experimental
    read catches: { ToolCatch }, -- experimental
    read isRightClick: boolean, -- experimental
}

--- Tools for the tool gun, on the server. onUse says what one of your tools does, with the
--- player, what they caught, and their settings, after the game checked they may change each
--- caught thing; onRightUse does the same for a right click, with one catch. use runs a tool for a
--- player, as the tool gun does, and gives back whether it ran and why not. onCheck lets a game
--- mode refuse a use.
declare Movement: SharedMovement -- experimental
declare Tools: SharedTools & { -- experimental
    onUse: (tool: string, hook: (player: ServerPlayer, catches: { ToolCatch }, settings: { read [string]: number | boolean | string }) -> ()) -> Connection, -- experimental
    onRightUse: (tool: string, hook: (player: ServerPlayer, catch: ToolCatch, settings: { read [string]: number | boolean | string }) -> ()) -> Connection, -- experimental
    use: (player: ServerPlayer, tool: string, catches: { ToolCatch }, settings: { read [string]: number | boolean | string }?, options: { read right: boolean? }?) -> (boolean, string?), -- experimental
    onCheck: (hook: (check: ToolCheck) -> boolean) -> Connection, -- experimental
} -- experimental

export type ServerEntities = EntityRegistry<ServerEntity, Entity | Character> & {
    personOf: (entity: Entity) -> Person?,
    countOwnedBy: (player: Player) -> number,
    spawn: (model: string, position: vector, options: EntitySpawnOptions?) -> ServerEntity,
    define: (name: string, definition: EntityDefinition) -> EntityKind, -- experimental
    save: (entities: { ServerEntity }, options: EntitySaveOptions?) -> SavedEntities,
    restore: (saved: (SavedEntities | JsonValue)?, options: EntityRestoreOptions?) -> RestoredEntities,
    onAllows: (hook: (check: AllowsCheck) -> boolean) -> Connection,
}

export type WeldOptions = {
    read strength: (number | false)?,
}

export type PistonOptions = {
    read strength: (number | false)?,
}

export type GrabOptions = {
    read distance: number?,
    read strength: number?,
    read keepFacing: boolean?,
    read switchesWeapons: boolean?,
}

export type PlayerThrowOptions = {
    read speed: number?,
    read spin: number?,
}

export type RespawnOptions = {
    read position: vector?,
    read rotation: vector?,
}

export type TeleportOptions = {
    read rotation: vector?,
    read velocity: vector?,
}

export type RopeOptions = {
    read length: number?,
    read tension: number?,
    read collide: boolean?,
    read over: Entity?,
    read strength: (number | false)?,
    read firstPoint: vector?, -- experimental
    read secondPoint: vector?, -- experimental
}

--- A hinge's motor: it turns the hinge at speed degrees a second, pushing with up to torque
--- newton-metres. With angle, degrees from where the hinge was made, it turns the hinge to that
--- angle at up to speed and holds it there, instead of spinning.
export type HingeMotor = {
    read speed: number?,
    read torque: number?,
    read angle: number?,
}

export type HingeOptions = {
    read axis: vector,
    read pivot: vector?,
    read strength: (number | false)?,
    read motor: HingeMotor?,
}

--- A ball joint (Physics.ball): it turns any way about pivot (the middle by default), up to swing
--- degrees off its rest and twist degrees about it (0, the default, is free).
export type BallOptions = { -- experimental
    read pivot: vector?, -- experimental
    read swing: number?, -- experimental
    read twist: number?, -- experimental
    read strength: (number | false)?, -- experimental
}

--- A slider (Physics.slider): the second slides along axis from min to max meters of where it
--- started (-1 to 1 by default), and nothing else.
export type SliderOptions = { -- experimental
    read axis: vector, -- experimental
    read min: number?, -- experimental
    read max: number?, -- experimental
    read strength: (number | false)?, -- experimental
}

--- A spring (Physics.spring): pulls the second back toward length meters from the first (the gap
--- when joined, by default) with stiffness (newtons a meter, 500 by default) and damping (50).
export type SpringOptions = { -- experimental
    read stiffness: number?, -- experimental
    read damping: number?, -- experimental
    read length: number?, -- experimental
    read strength: (number | false)?, -- experimental
}

export type PushOptions = {
    read position: vector,
    read radius: number,
    read push: number,
    read ignore: { read Entity | Player }?,
    read falloff: boolean?,
}

export type ServerRaycastHit = RaycastHit<ServerEntity>

export type ServerHit = ServerRaycastHit -- deprecated: use ServerRaycastHit

declare extern type Projectile with
    position: vector
    velocity: vector
    read age: number
    read owner: ServerPlayer?
    target: vector?
    function isValid(self): boolean
    function destroy(self): ()
end

export type ProjectileOptions = {
    read origin: vector?,
    read direction: vector?,
    read speed: number?,
    read velocity: vector?,
    read gravity: number?,
    read drag: number?,
    read lifetime: number?,
    read bounces: number?,
    read bounciness: number?,
    read stick: boolean?,
    read damage: number?,
    read push: number?,
    read model: string?,
    read modelRotation: vector?,
    read owner: ServerPlayer?,
    read target: vector?,
    read turnSpeed: number?,
    read acceleration: number?,
    read maxSpeed: number?,
    read steerAfterSeconds: number?,
    read trail: string?,
    read onHit: ((projectile: Projectile, hit: ServerRaycastHit) -> ())?,
    read onExpire: ((projectile: Projectile) -> ())?,
    read turnRate: number?, -- deprecated: use turnSpeed
    read steerAfter: number?, -- deprecated: use steerAfterSeconds
}

export type HitscanOptions = {
    read direction: vector?,
    read spread: number?,
    read damage: number?,
    read range: number?,
    read push: number?,
}

export type BeamShotOptions = {
    read direction: vector?,
    read spread: number?,
    read damage: number?,
    read range: number?,
    read push: number?,
    read style: BeamStyle?,
    read sag: number?,
    read width: number?,
    read duration: number?,
    read brightness: number?,
    read color: Color?,
    read reach: number?,
}

export type Shot = {
    read player: Person,
    read weapon: ServerWeapon,
    read slot: WeaponSlot?,
    read origin: vector,
    read direction: vector,
    read lookDirection: vector,
    read isAiming: boolean,
    read spread: number,
    read damage: number,
    read range: number,
    read charge: number,
    hitscan: (self: Shot, options: HitscanOptions?) -> ServerRaycastHit?,
    beam: (self: Shot, options: BeamShotOptions?) -> ServerRaycastHit?,
    projectile: (self: Shot, options: ProjectileOptions?) -> Projectile,
    melee: (self: Shot, options: MeleeOptions?) -> { ServerRaycastHit },
    throw: (self: Shot, options: ThrowOptions) -> ServerEntity,
}

export type MeleeOptions = {
    read range: number?,
    read arc: number?,
    read damage: number?,
    read push: number?,
}

export type ThrowOptions = {
    read model: string,
    read speed: number?,
    read spin: number?,
    read tags: { string }?,
}

-- How a vehicle is driven: throttle from -1 (reverse) to 1, steer from
-- -1 (left) to 1 (right), brake from 0 to 1, all 0 when left out. power
-- is how much of the engine's force a full throttle uses, from 0 to 2
-- (1 when left out), like changing gear.
export type DriveControls = {
    read throttle: number?,
    read steer: number?,
    read brake: number?,
    read power: number?,
    read handbrake: boolean?, -- experimental
}

-- A box of water: its top is the surface. Density in kilograms per cubic
-- meter (1000 is fresh water), drag 1 for blunt things.
export type WaterOptions = {
    read position: vector,
    read size: vector,
    read density: number?,
    read drag: number?,
}

declare extern type Water with
    read position: vector
    read size: vector
    read density: number
    read drag: number
    function isValid(self): boolean
    function destroy(self): ()
end

export type ServerPhysics = PhysicsQueries<ServerEntity> & {
    push: (options: PushOptions) -> { ServerEntity },
    addWater: (options: WaterOptions) -> Water,
    weld: (first: Entity | EntityBone, second: Entity | EntityBone, options: WeldOptions?) -> ServerJoint,
    saveJoint: (joint: ServerJoint) -> SavedJoint,
    restoreJoint: (first: ServerEntity, second: ServerEntity, saved: SavedJoint) -> ServerJoint,
    rope: (first: Entity | EntityBone, second: Entity | EntityBone, options: RopeOptions?) -> ServerJoint,
    hinge: (first: Entity | EntityBone, second: Entity | EntityBone, options: HingeOptions) -> ServerJoint,
    piston: (first: Entity | EntityBone, second: Entity | EntityBone, options: PistonOptions?) -> ServerJoint,
    ball: (first: Entity | EntityBone, second: Entity | EntityBone, options: BallOptions?) -> ServerJoint, -- experimental
    slider: (first: Entity | EntityBone, second: Entity | EntityBone, options: SliderOptions) -> ServerJoint, -- experimental
    spring: (first: Entity | EntityBone, second: Entity | EntityBone, options: SpringOptions?) -> ServerJoint, -- experimental
    noCollide: (first: Entity | EntityBone, second: Entity | EntityBone) -> ServerJoint, -- experimental
    jointsOf: (entity: Entity) -> { ServerJoint },
}

export type ServerEvents = CommonEvents & {
    PlayerJoined: Signal<ServerPlayer>,
    PlayerSpawned: Signal<ServerPlayer>,
    WeaponFired: Signal<ServerPlayer, ServerWeapon, ServerRaycastHit?>,
    WeaponEmptied: Signal<ServerPlayer, ServerWeapon>,
    WeaponReloaded: Signal<ServerPlayer, ServerWeapon>,
    PlayerHit: Signal<PlayerHit>,
    PlayerLanded: Signal<PlayerLanding>, -- experimental
    CharacterHit: Signal<CharacterHit>, -- experimental
    CharacterDamaged: Signal<Character, number, CharacterHit?>, -- experimental
    CharacterDied: Signal<Character, CharacterHit?>, -- experimental
    CharacterFired: Signal<Character, ServerWeapon, ServerRaycastHit?>, -- experimental
    CharacterArrived: Signal<Character, vector>, -- experimental
    CharacterNoticed: Signal<CharacterNotice>, -- experimental
    CharacterLostTrack: Signal<CharacterLostTrack>, -- experimental
    EntityHit: Signal<EntityHit>,
    WaterEntered: Signal<ServerEntity | ServerPlayer | Character, vector, number>,
    JointBroken: Signal<JointBreak>,
    PlayerUsed: Signal<ServerPlayer, ServerEntity?>,
    VoiceHearing: Signal<VoiceHearing>,
    SpawnRequested: Signal<SpawnRequest>,
    SeatRequested: Signal<SeatRequest>,
    PlayerLeft: Signal<ServerPlayer>,
    PlayerDamaged: Signal<ServerPlayer, number, PlayerHit?>,
    PlayerDied: Signal<ServerPlayer, PlayerHit?>,
    EntitySpawned: Signal<ServerEntity>,
    EntityOwnerChanged: Signal<ServerEntity, ServerPlayer?>,
    EntityDestroyed: Signal<number>, -- deprecated: use EntityRemoved
    ActiveWeaponChanged: Signal<ServerPlayer, ServerWeapon?>,
    EntityRemoved: Signal<Entity>,
    PermissionsChanged: Signal<ServerPlayer>,
    RolesChanged: Signal<ServerPlayer, { string }, { string }>,
    FreedomChanged: Signal<FreedomChange>,
    SessionStarted: Signal<>,
    SessionEnding: Signal<>,
    StatusAdded: Signal<ServerEntity, AppliedStatus>,
    StatusChanged: Signal<ServerEntity, AppliedStatus>,
    StatusRemoved: Signal<ServerEntity, AppliedStatus, StatusEnd>,
    InteractionRequested: Signal<InteractionRequest>,
    BanAppealed: Signal<Ban>,
    NavigationRebuilt: Signal<>, -- experimental
}

export type ServerNet = NetDefinitions & {
    listen: <T>(descriptor: NetDescriptor<T>, handler: (sender: ServerPlayer, payload: T) -> ()) -> Connection,
    sendTo: <T>(descriptor: NetDescriptor<T>, recipient: Player, payload: T) -> (),
    broadcast: <T>(descriptor: NetDescriptor<T>, payload: T) -> (),
}

export type HttpResponse = {
    read ok: boolean,
    read status: number,
    read body: string,
    read headers: { read [string]: string },
    read problem: string?,
    read json: JsonValue?,
}

export type HttpMethod = "GET" | "POST" | "PUT" | "PATCH" | "DELETE"

-- A secret the host gave this mod in mod-secrets.toml. Its value never reaches Luau: join it to
-- text with .. and put it in a request's url, headers, or body, and the game sends the value.
declare extern type HttpSecret with
    function __concat(self, other: string | number | HttpSecret): HttpSecret
end

export type HttpText = string | HttpSecret

export type HttpRequest = {
    read url: HttpText,
    read method: HttpMethod?,
    read headers: { read [string]: HttpText }?,
    read body: HttpText?,
    read json: JsonValue?,
    read timeoutSeconds: number?,
}

export type PermissionDefinition = {
    read description: string,
    read default: PermissionDefault,
}

export type PermissionCheck = {
    read player: ServerPlayer,
    read permission: PermissionDescriptor,
    read target: ServerPlayer?,
    -- What the player's roles say: true when one gives it, false when one denies it (deny
    -- wins), nil when none mentions it.
    read fromRoles: boolean?,
}

-- Who may use a freedom: "everyone", "staff" (the moderator rank and up), "nobody", or a role's
-- name, like "vip".
export type FreedomWho = string

-- A player's freedom went on or off. reason is set when the game turned it off, not the player:
-- the host stopped allowing it, or a game mode locked it.
export type FreedomChange = {
    read player: ServerPlayer,
    read freedom: string,
    read isOn: boolean,
    read reason: string?,
}

-- onToggled runs on the server when a player's freedom goes on or off, with the same change as
-- Events.FreedomChanged: put your jetpack on their back there.
export type FreedomDefinition = {
    read title: string,
    read default: FreedomWho?,
    read onToggled: ((change: FreedomChange) -> ())?,
}

-- who is who may use it now: the host's choice, else the game mode's, else default. lockReason is a
-- game mode's reason while it locks the freedom off.
export type FreedomDescriptor = {
    read name: string,
    read title: string,
    read default: FreedomWho,
    read who: FreedomWho,
    read mod: string,
    read lockReason: string?,
}

export type RoleDefinition = {
    read title: string?,
    read color: Color?,
    read badge: string?,
    read permissions: { string }?,
    read deny: { string }?,
    read public: boolean?,
    read shared: boolean?,
    read limits: { read [string]: number }?, -- experimental
}

export type RoleDescriptor = {
    read name: string,
    read title: string,
    read color: Color?,
    read badge: string?,
    read permissions: { string },
    read deny: { string },
    read isPublic: boolean,
    read mod: string,
    read limits: { read [string]: number }, -- experimental
}

export type RoleGrantOptions = {
    read duration: number?,
    read expiresAt: number?,
    read by: string?,
    read source: string?,
}

-- What players are kept from knowing. Each one left out stays as it is.
export type SecretSettings = {
    read deaths: boolean?,
    read positions: boolean?,
}

export type CurrentSecrets = {
    read deaths: boolean,
    read positions: boolean,
}

declare Players: PlayerRegistry<ServerPlayer> & {
    addBot: (options: BotOptions?) -> ServerPlayer,
    maxBots: () -> number,
    setSecrets: (secrets: SecretSettings) -> (),
    getSecrets: () -> CurrentSecrets,
    keepDeathsSecret: (secret: boolean) -> (), -- deprecated: use setSecrets({ deaths = ... })
    keepPositionsSecret: (secret: boolean) -> (), -- deprecated: use setSecrets({ positions = ... })
    areDeathsSecret: () -> boolean, -- deprecated: use getSecrets().deaths
    arePositionsSecret: () -> boolean, -- deprecated: use getSecrets().positions
}
declare Entities: ServerEntities
declare Physics: ServerPhysics
export type SurfaceSoundSettings = {
    read walk: string?,
    read run: string?,
    read jump: string?,
    read land: string?,
    read impact: string?,
    read impactHeavy: string?,
    read breaking: string?,
    read scrape: string?,
    read roll: string?,
}

export type SurfaceSoundSet = SurfaceSoundSettings -- deprecated: use SurfaceSoundSettings

declare Sounds: SoundPlayer & {
    setSurfaceSounds: (surface: string, sounds: SurfaceSoundSettings) -> (),
    getSurfaceSounds: (surface: string) -> SurfaceSoundSettings,
}

export type ModelDescriptor = {
    read name: string,
    read kind: "prop" | "rig",
    read surface: string?,
    read mass: number?,
    read health: number?,
    read pieces: { string },
    read parts: { ModelPartDescriptor },
    read bones: { BoneDescriptor },
    read clips: { ClipDescriptor },
    read shapes: { string },
}

export type ModelFacts = ModelDescriptor -- deprecated: use ModelDescriptor

declare Models: ModelLookup<ModelDescriptor>
declare Events: ServerEvents
declare Spawnlist: SharedSpawnlist & {
    canUse: (item: SpawnItem | string, player: ServerPlayer) -> boolean,
    remove: (item: SpawnItem | string) -> (),
}
declare Net: ServerNet
declare Use: {
    read range: number,
    targetOf: (player: ServerPlayer) -> ServerEntity?,
}

export type Ban = {
    read address: string?,
    read accountId: string?,
    read name: string?,
    read reason: string,
    read note: string?,
    read by: string?,
    read bannedAt: number,
    read expiresAt: number?,
    read secondsLeft: number?,
    read appealedAt: number?,
    read appeal: string?,
}

export type BanOptions = {
    read duration: number?,
    read by: string?,
    read note: string?,
}

export type BanAddOptions = BanOptions & {
    read reason: string,
    read accountId: string?,
    read address: string?,
    read name: string?,
}

export type ConfigFile = {
    read file: string,
    read values: { [string]: JsonValue }?,
    read problem: string?,
}

export type NextMatchOptions = {
    read gameMode: string,
    read map: string?,
}

-- How far each tier of Session.setInterestReach goes, in meters, how many times a second its
-- people and things are sent, and how many near people come every snapshot before the rest
-- count as a crowd.
export type InterestTierSettings = {
    read near: number?,
    read middle: number?,
    read middleRate: number?,
    read farRate: number?,
    read nearLimit: number?,
    read crowdRate: number?,
}

-- The tiers in use now (Session.getInterestTiers), every one set.
export type CurrentInterestTiers = {
    read near: number,
    read middle: number,
    read middleRate: number,
    read farRate: number,
    read nearLimit: number,
    read crowdRate: number,
}

-- Which engine systems Session.setSystems switches on or off. Each one left out stays as it is.
export type EngineSystemSettings = {
    read propDamage: boolean?,
    read shotRewind: boolean?,
}

-- Which engine systems run in this match. Everything is on unless the game mode switched it off.
export type CurrentEngineSystems = {
    read propDamage: boolean,
    read shotRewind: boolean,
}

-- How player:sit and character:sit take a seat: evenIfTaken sits them even where someone else sits.
export type SitOptions = {
    read evenIfTaken: boolean?,
}

-- One seat to give an entity (entity.seats = { ... }), in its own space: where the sitter's
-- middle goes, the way they face in degrees around up (0 is the entity's +Z, a vehicle's front),
-- where they step off to (their feet), and the body animation they sit with.
export type SeatDefinition = {
    read position: vector,
    read facing: number?,
    read exits: { vector }?,
    read drives: boolean?,
    read usable: boolean?,
    read pose: string?,
}

-- How an entity hangs on what it's attached to: on one of a person's bones, moved and turned in
-- that bone's own space (degrees), drawn bigger or smaller, and solid or not.
export type AttachOptions = {
    read point: string?, -- experimental
    read bone: string?,
    read offset: vector?,
    read rotation: vector?,
    read scale: number?,
    read collide: boolean?,
}

export type ZoneMember = ServerEntity | ServerPlayer | Character

export type ZoneOptions = {
    read shape: ZoneShape?,
    read position: vector?,
    read rotation: vector?,
    read size: vector?,
    read radius: number?,
    read height: number?,
    read entity: Entity?,
    read tags: { string }?,
    read kinds: { ZoneMemberKind }?,
    read withTag: string?,
    read visibleTo: ZoneVisibility?,
    read mapPoint: MapPoint?,
    read barrier: boolean?, -- experimental
    read drawn: boolean?, -- experimental
    read ladder: boolean?, -- experimental
    read touching: boolean?, -- experimental
}

declare extern type ServerZone extends Zone with
    position: vector
    rotation: vector
    size: vector
    drawn: boolean -- experimental
    radius: number
    height: number
    visibleTo: ZoneVisibility
    read entered: Signal<ZoneMember>
    read left: Signal<ZoneMember>
    function inside(self): { ZoneMember }
    function destroy(self): ()
    function openFor(self, person: ServerPlayer | Character): () -- experimental
    function closeFor(self, person: ServerPlayer | Character): () -- experimental
    function isOpenFor(self, person: ServerPlayer | Character): boolean -- experimental
end

declare Zones: {
    add: (options: ZoneOptions) -> ServerZone,
    all: () -> { ServerZone },
    withTag: (tag: string) -> { ServerZone },
    at: (position: vector) -> { ServerZone },
}

export type MapPoint = {
    read kind: string,
    read position: vector,
    read facing: number,
    read size: vector,
    read properties: { [string]: string },
}

declare Maps: {
    points: (model: string) -> { MapPoint },
    killHeight: () -> number,
}

-- How one listener hears one speaker. VoiceHearing handlers change it.
export type VoiceHearing = {
    read speaker: ServerPlayer,
    read listener: ServerPlayer,
    how: "radio" | "nearby" | "none",
    meters: number,
}

declare Voice: {
    setReach: (reach: VoiceReach, meters: number?) -> (),
    getReach: () -> VoiceReach,
    getReachMeters: () -> number,
    quality: () -> VoiceQuality,
}

declare Session: {
    current: () -> SessionDescriptor?,
    next: (options: NextMatchOptions?) -> (),
    bots: () -> BotFill?,
    modeSettings: () -> { read [string]: ModeSettingValue },
    gameModes: () -> { GameModeDescriptor },
    maps: (gameMode: string?) -> { MapDescriptor },
    mapFit: (gameMode: string, map: string) -> MapFit,
    setInterestReach: (meters: number?, tiers: InterestTierSettings?) -> (),
    getInterestReach: () -> number?,
    getInterestTiers: () -> CurrentInterestTiers,
    setSystems: (systems: EngineSystemSettings) -> (),
    getSystems: () -> CurrentEngineSystems,
    setGravity: (gravity: vector) -> (), -- experimental
    getGravity: () -> vector, -- experimental
    setTimeScale: (scale: number) -> (), -- experimental
    getTimeScale: () -> number, -- experimental
}

declare Log: LogService & {
    record: (text: string) -> (),
}

declare Config: {
    load: (template: string?) -> ConfigFile,
    parse: (text: string, name: string?) -> ConfigFile,
}

declare Console: {
    command: (name: string, options: ConsoleCommandOptions, handler: (caller: ServerPlayer?, text: string) -> ()) -> Connection,
    runCommand: (text: string, caller: ServerPlayer?) -> boolean,
    commands: () -> { ConsoleCommandDescriptor },
}

declare Bans: {
    all: () -> { Ban },
    list: () -> { Ban }, -- deprecated: use all
    add: (ban: BanAddOptions) -> (),
    remove: (accountIdOrAddress: string) -> boolean,
}

declare Http: {
    request: (request: HttpRequest, callback: ((response: HttpResponse) -> ())?) -> (),
    get: (url: HttpText, callback: (response: HttpResponse) -> ()) -> (),
    post: (url: HttpText, json: JsonValue, callback: ((response: HttpResponse) -> ())?) -> (),
    secret: (name: string) -> HttpSecret?,
}

--- A limit a mod defines (Permissions.defineLimit): what it counts, and how much everyone gets
--- when no rank or role says otherwise, from 0 to 1000000000.
export type LimitDefinition = { -- experimental
    read description: string, -- experimental
    read default: number, -- experimental
}

--- A defined limit: its full name ("mod:name"), what it counts, its default, and the mod that
--- defined it.
export type LimitDescriptor = { -- experimental
    read name: string, -- experimental
    read description: string, -- experimental
    read default: number, -- experimental
    read mod: string, -- experimental
}

--- What Permissions.onLimit is asked: a player's rank value for a limit.
export type LimitCheck = { -- experimental
    read player: Player, -- experimental
    read limit: LimitDescriptor, -- experimental
}

declare Permissions: {
    define: (name: string, definition: PermissionDefinition) -> PermissionDescriptor,
    has: (player: Player, name: string | PermissionDescriptor, target: Player?) -> boolean,
    all: () -> { PermissionDescriptor },
    onCheck: (hook: (check: PermissionCheck) -> boolean) -> Connection,
    refresh: (player: Player?) -> (),
    setLevel: (player: Player, level: number) -> (),
    defineLimit: (name: string, definition: LimitDefinition) -> LimitDescriptor, -- experimental
    limits: () -> { LimitDescriptor }, -- experimental
    onLimit: (hook: (check: LimitCheck) -> number?) -> Connection, -- experimental
}

declare Freedoms: {
    define: (name: string, definition: FreedomDefinition) -> FreedomDescriptor,
    all: () -> { FreedomDescriptor },
    set: (name: string, who: FreedomWho?) -> (),
    setDefault: (name: string, who: FreedomWho) -> (),
    lock: (name: string, reason: string) -> (),
    unlock: (name: string) -> (),
}

declare Roles: {
    define: (name: string, definition: RoleDefinition?) -> RoleDescriptor,
    grant: (player: Player, role: string | RoleDescriptor, options: RoleGrantOptions?) -> RoleGrant,
    revoke: (player: Player, role: string | RoleDescriptor) -> boolean,
    all: () -> { RoleDescriptor },
    get: (name: string) -> RoleDescriptor?,
}

export type WalkerSizeOptions = {
    read radius: number?,
    read height: number?,
    read jumps: boolean?, -- experimental
}

--- A link between two places paths can't walk between (Navigation.addLink): whether it goes both
--- ways (true by default), and whether a walker jumps at its start rather than walking across.
export type NavigationLinkOptions = { -- experimental
    read bothWays: boolean?, -- experimental
    read jump: boolean?, -- experimental
}

--- How Navigation.rebuild works: background bakes the changed ground on other cores and returns at
--- once; routes keep the old ground until the new lands, and Events.NavigationRebuilt says when.
export type NavigationRebuildOptions = { -- experimental
    read background: boolean?, -- experimental
}

--- A link Navigation.addLink made.
declare extern type NavigationLink with -- experimental
    read id: number -- experimental
    function destroy(self): () -- experimental
    function isValid(self): boolean -- experimental
end

-- keepPlayersOn keeps players on reachable ground (as keepReachableFrom left it).
export type NavigationSettings = {
    read keepPlayersOn: boolean?,
}

export type CurrentNavigationSettings = {
    read keepPlayersOn: boolean,
}

declare Navigation: {
    path: (from: vector, to: vector, size: WalkerSizeOptions?) -> { vector }?,
    closestPoint: (position: vector) -> vector?,
    rebuild: (options: NavigationRebuildOptions?) -> (),
    keepReachableFrom: (points: { vector }) -> (),
    setSettings: (settings: NavigationSettings) -> (),
    getSettings: () -> CurrentNavigationSettings,
    addLink: (from: vector, to: vector, options: NavigationLinkOptions?) -> NavigationLink, -- experimental
}

-- Anything that can take damage or carry a status: a player, a
-- character (experimental), or any other entity.
export type DamageTarget = ServerPlayer | Character | ServerEntity

-- A hit on its way through the damage rules. entity is what was hit,
-- a player's or character's body too; player or character says who,
-- when it's a person. Change damage, or set allowed to false to stop it.
export type DamageHit = {
    read entity: ServerEntity,
    read player: ServerPlayer?,
    read character: Character?,
    read attacker: Person?,
    read inflictor: ServerEntity?,
    read weapon: ServerWeapon?,
    read kind: DamageKind,
    read bodyPart: BodyPart?,
    read wheel: number?, -- experimental
    read point: vector,
    read direction: vector,
    damage: number,
    allowed: boolean,
    cancelled: boolean, -- deprecated: use allowed = false
}

export type DamageRuleOptions = {
    read order: number?,
}

declare Damage: {
    setMultiplier: (bodyPart: BodyPart, multiplier: number) -> (),
    getMultiplier: (bodyPart: BodyPart) -> number,
    explode: (options: ExplosionOptions) -> { ServerEntity },
    setBlood: (options: BloodSettings) -> (),
    setRagdolls: (options: RagdollSettings) -> (),
    setPropDamage: (options: PropDamageSettings) -> (),
    getBlood: () -> CurrentBlood,
    getRagdolls: () -> CurrentRagdolls,
    getPropDamage: () -> CurrentPropDamage,
    defineKind: (name: string) -> DamageKindDescriptor,
    kinds: () -> { DamageKindDescriptor },
    setResistance: (target: DamageTarget, kind: DamageKind | DamageKindDescriptor, resistance: number) -> (),
    getResistance: (target: DamageTarget, kind: DamageKind | DamageKindDescriptor) -> number,
    addRule: (rule: (hit: DamageHit) -> (), options: DamageRuleOptions?) -> Connection,
    deal: (target: DamageTarget, amount: number, options: DamageOptions?) -> number,
}

export type StatusEnd = "ended" | "removed" | "died"

-- A status on something, as the server has it.
export type AppliedStatus = {
    read name: string,
    read stacks: number,
    read secondsLeft: number,
    read duration: number,
    read owner: Person?,
}

export type StatusDefinition = {
    read duration: number?,
    read stacking: StatusStacking?,
    read maxStacks: number?,
    read tickSeconds: number?,
    read visibleTo: ValueVisibility?,
    read onTick: ((target: ServerEntity, status: AppliedStatus) -> ())?,
}

export type StatusOptions = {
    read duration: number?,
    read stacks: number?,
    read owner: Person?,
}

declare Status: {
    define: (name: string, definition: StatusDefinition?) -> StatusDescriptor,
    apply: (target: DamageTarget, status: string | StatusDescriptor, options: StatusOptions?) -> boolean,
    remove: (target: DamageTarget, status: string | StatusDescriptor) -> boolean,
    of: (target: DamageTarget) -> { AppliedStatus },
    get: (target: DamageTarget, status: string | StatusDescriptor) -> AppliedStatus?,
    all: () -> { StatusDescriptor },
}

export type InteractionTargets = "entities" | "people" | "everything"

export type InteractionDefinition = {
    read text: string,
    read run: (player: ServerPlayer, target: ServerEntity) -> (),
    read canRun: ((player: ServerPlayer, target: ServerEntity) -> (boolean, ...(string | TranslationValues)))?,
    read group: string?,
    read icon: string?,
    read order: number?,
    read range: number?,
    read on: InteractionTargets?,
    read anyone: boolean?,
    read permission: (string | PermissionDescriptor)?,
    read fewestTargets: number?,
}

export type InteractionDescriptor = {
    read name: string,
    read text: string,
    read group: string?,
    read order: number,
    read range: number,
    read mod: string,
}

-- Runs before an interaction is offered to a player and again before it
-- runs. Set allowed to false to stop it, like a protection mod would.
export type InteractionRequest = {
    read player: ServerPlayer,
    read target: ServerEntity,
    read interaction: string,
    allowed: boolean,
    reason: string?,
}

export type ServerToastOptions = {
    read seconds: number?,
    read key: string?,
    read to: ServerPlayer?,
}

declare Toasts: { -- experimental
    show: (text: string, options: ServerToastOptions?) -> (), -- experimental
}

declare Interactions: {
    read range: number,
    add: (name: string, definition: InteractionDefinition) -> Connection,
    all: () -> { InteractionDescriptor },
}

declare Weapons: WeaponsService & {
    setSlots: (slots: { WeaponSlotRule }) -> (),
    projectile: (options: ProjectileOptions) -> Projectile,
    onFire: (weapon: WeaponDescriptor | string, hook: (shot: Shot) -> ()) -> Connection,
    onAction: (weapon: WeaponDescriptor | string, handler: (person: Person, action: WeaponAction, isDown: boolean) -> ()) -> Connection,
}

export type DatabaseQuery = {
    read where: { read [string]: string | number | boolean }?,
    read orderBy: string?,
    read descending: boolean?,
    read atLeast: (string | number | boolean)?,
    read atMost: (string | number | boolean)?,
    read limit: number?,
    read offset: number?,
}

export type DatabaseRecord = {
    read key: string,
    read value: JsonValue,
}

export type DatabaseValue = JsonValue | SavedEntities

export type DatabaseTableOptions = {
    read indexes: { string }?,
}

declare extern type DatabaseTable with
    read name: string
    function get(self, key: string): JsonValue?
    function set(self, key: string, value: DatabaseValue?): DataChange
    function remove(self, key: string): DataChange
    function find(self, query: DatabaseQuery?): { DatabaseRecord }
    function count(self, query: DatabaseQuery?): number
    function clear(self): DataChange
    function shareWith(self, mods: { string }): ()
end

declare Database: {
    table: (name: string, options: DatabaseTableOptions?) -> DatabaseTable,
    transaction: (change: () -> ()) -> DataChange,
}

-- What Files.read gives back: the file's bytes as a string, or why it
-- couldn't be read (no such file, too big, a link, held by another program).
export type FileContents = {
    read text: string?,
    read problem: string?,
}

-- What Files.write, Files.append, and Files.remove give back.
export type FileChange = {
    read problem: string?,
}

export type FileEntry = {
    read name: string,
    read path: string,
    read isFolder: boolean,
    read size: number,
    read modifiedAt: number,
}

declare Files: {
    read: (path: string) -> FileContents,
    write: (path: string, text: string) -> FileChange,
    append: (path: string, text: string) -> FileChange,
    remove: (path: string) -> FileChange,
    exists: (path: string) -> boolean,
    all: (folder: string?) -> { FileEntry },
}

export type SqlValue = string | number | boolean | buffer

export type SqlValues = { read SqlValue } | { read [string]: SqlValue }

-- A row, by column name. NULL columns are left out. Whole numbers too big
-- to be exact in Luau come back as text.
export type SqlRow = { read [string]: string | number | buffer }

export type SqlResult = {
    read rows: { SqlRow },
    read columns: { string },
    read changes: number,
    read insertedId: number?,
    read problem: string?,
}

declare Sql: {
    run: (statement: string, values: SqlValues?) -> SqlResult,
    transaction: (change: () -> ()) -> (),
}

-- ran: ticks since the last reset; behind: ticks the server owed by the clock but didn't run.
-- averageSeconds and longestSeconds: how long one tick took, the physics engine's step included,
-- timed from the tick's start to its end.
export type ProfileTicks = {
    read perSecond: number,
    read ran: number,
    read behind: number,
    read averageSeconds: number,
    read longestSeconds: number,
    read slowestPercentSeconds: number,
}

-- One engine part in the worst tick (ProfileWorstTick): its name, as in report.sections, and its time
-- in that tick.
export type ProfileTickPart = { -- experimental
    read name: string,
    read seconds: number,
}

-- The longest tick since the last reset. seconds: its whole length, timed like ticks. sections: up
-- to 12 of its engine parts, biggest first. Parts nest as in report.sections.
export type ProfileWorstTick = { -- experimental
    read seconds: number,
    read sections: { ProfileTickPart },
}

-- sentBytes: everything sent to the player since they joined. Two reports apart give a rate.
export type PlayerTraffic = {
    read player: ServerPlayer,
    read sentBytes: number,
}

export type ServerTraffic = {
    read sentBytes: number,
    read receivedBytes: number,
    read sentPackets: number,
    read receivedPackets: number,
    read players: { PlayerTraffic },
}

export type ServerProfileReport = {
    read framesPerSecond: number,
    read frames: number,
    read sections: { ProfileTiming },
    read mods: { ModProfileTiming },
    read counts: {
        read entities: number,
        read effects: number,
        read projectiles: number,
        read sounds: number,
        read lines: number,
    },
    read ticks: ProfileTicks,
    read worstTick: ProfileWorstTick, -- experimental
    read network: ServerTraffic,
}

declare Profiler: {
    report: () -> ServerProfileReport,
    memory: () -> ProfileMemory, -- experimental
    reset: () -> (),
    startDetail: () -> (),
    stopDetail: () -> (),
    startRecording: (options: ProfileRecordingOptions?) -> (), -- experimental
    stopRecording: () -> (), -- experimental
    samples: () -> ProfileSamples, -- experimental
    measure: (name: string, work: (...any) -> ...any, ...any) -> ...any, -- experimental
}

-- A light every player sees, as an entity with no model: move it, attach it, and destroy it like one.
declare Lights: {
    point: (options: EntityLightOptions?) -> ServerEntity,
    spot: (options: EntityLightOptions?) -> ServerEntity,
}

export type SpawnOptions = EntitySpawnOptions -- deprecated: use EntitySpawnOptions
