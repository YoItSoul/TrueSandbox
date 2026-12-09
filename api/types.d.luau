export type Color = { read r: number, read g: number, read b: number, read a: number? }
export type Point2 = { read x: number, read y: number } | vector

export type JsonValue = string | number | boolean | { JsonValue } | { [string]: JsonValue }

export type Connection = {
    disconnect: (self: Connection) -> (),
    isConnected: (self: Connection) -> boolean,
}

export type Signal<T...> = {
    connect: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
    once: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
}

export type Binding<T> = {
    get: (self: Binding<T>) -> T,
}

export type PlayerBindings = {
    read health: Binding<number>,
    read maxHealth: Binding<number>,
    read ammo: Binding<number>,
    read reserveAmmo: Binding<number>,
}

export type ValueVisibility = "server" | "owner" | "everyone"
export type VoiceReach = "everyone" | "team" | "nearby"
export type VoiceQuality = "low" | "standard" | "high" | "studio"
export type AgeRating = "13+" | "16+"

export type ValueOptions = {
    read visibleTo: ValueVisibility?,
}

export type JointKind = "weld" | "rope" | "hinge" | "piston" | "ball" | "slider" | "spring" | "no_collide"

-- What a player's movement keys say: forward and right from -1 to 1.
-- One place to sit on an entity, in its own space. occupant is who sits in it now: on the
-- server, a player or a character.
export type Seat<P = Player> = {
    read position: vector,
    read facing: number,
    read exits: { vector },
    read drives: boolean,
    read usable: boolean,
    read pose: string?,
    read occupant: P?,
}

export type VehicleSeat = Seat -- deprecated: use Seat

export type ZoneShape = "box" | "sphere" | "capsule"
export type ZoneMemberKind = "player" | "character" | "entity"
export type ZoneVisibility = "server" | "everyone"

declare extern type Zone with
    read id: number
    read shape: ZoneShape
    read position: vector
    read rotation: vector
    read size: vector
    read radius: number
    read height: number
    read entity: Entity?
    read tags: { string }
    read kinds: { ZoneMemberKind }
    read withTag: string?
    read visibleTo: ZoneVisibility
    read barrier: boolean -- experimental
    read drawn: boolean -- experimental
    read ladder: boolean -- experimental
    read touching: boolean -- experimental
    read mod: string?
    read entered: Signal<Entity | Player>
    read left: Signal<Entity | Player>
    function isValid(self): boolean
    function contains(self, point: vector): boolean
    function hasTag(self, tag: string): boolean
    function isOpenFor(self, player: Player): boolean -- experimental
end

export type MoveInput = {
    forward: number,
    right: number,
    jump: boolean,
    run: boolean,
    crouch: boolean,
}

export type MaterialPreset = "paint" | "wind_foliage" | "water" | "glass" | "emissive"

-- Jolt's soft body settings. Reading entity.soft gives all of them;
-- setting it takes any of them.
export type SoftSettings = {
    read pressure: number?,
    read stiffness: number?,
    read damping: number?,
    read shrinking: number?,
    read passes: number?,
}

-- One bone of a ragdoll (Entities.spawn(model, at, { ragdoll = true })): where it is in the
-- world, which way it's turned (degrees), whether it's frozen where it is, the bone it hangs
-- from (nil for the first bone), and whether it was cut off its parent (bone:cut() on the server).
declare extern type EntityBone with
    read name: string
    read entity: Entity
    read parent: EntityBone?
    read position: vector
    read rotation: vector
    read frozen: boolean
    read isCut: boolean
    function isValid(self): boolean
end

-- How a camera entity sees (entity.camera): its field of view in degrees (70 to start), the
-- distance it focuses at in meters (nil keeps everything sharp), and how much what's out of focus
-- blurs, from 0 to 1 (0.1 to start).
-- Layers drawn over the world on your screen (Looks.set, and a film camera's look), each optional: exposure in stops (-4 to
-- 4, 0), brightness (-1 to 1, 0), contrast and saturation (0 to 2, 1), a tint (white), bloom (0 to
-- 1, 0) above bloomThreshold (0 to 4, 1), vignette (0 to 1, 0) and its softness (0 to 1, 0.5),
-- grain, aberration and sharpen (0 to 1, 0), and letterbox: 0, or a width-to-height ratio from 1
-- to 4, like 2.39.
export type ScreenLook = {
    read exposure: number?,
    read brightness: number?,
    read contrast: number?,
    read saturation: number?,
    read tint: Color?,
    read bloom: number?,
    read bloomThreshold: number?,
    read vignette: number?,
    read vignetteSoftness: number?,
    read grain: number?,
    read aberration: number?,
    read sharpen: number?,
    read letterbox: number?,
}

export type CameraLens = {
    read fieldOfView: number?,
    read focus: number?,
    read blur: number?,
    read look: ScreenLook?,
    read shake: number?,
}

-- A ragdoll's pose: each bone's turn from rest in degrees, by the bone's name. A physics bone's turn
-- is in the body's own space; any other bone (fingers, eyes, the jaw) turns around its own rest
-- axes, from its parent. Where each bone is follows from the ragdoll's own skeleton, so a pose
-- fits any ragdoll with bones of those names.
export type Pose = { [string]: vector }

-- A light on an entity: a lamp, a torch, a glowing crystal. offset and direction are in the
-- entity's own space, so the light follows it.
export type EntityLight = {
    read kind: "point" | "spot",
    read color: Color,
    read brightness: number,
    read range: number,
    read angle: number,
    read flicker: number,
    read shadows: boolean,
    read offset: vector,
    read direction: vector,
}

export type EntityLightOptions = {
    read kind: ("point" | "spot")?,
    read color: Color?,
    read brightness: number?,
    read range: number?,
    read angle: number?,
    read flicker: number?,
    read shadows: boolean?,
    read offset: vector?,
    read direction: vector?,
}

-- Entity:getValue. It's a type of its own because VS Code's Luau extension can't read a
-- generic function written inside a declared type.
export type EntityGetValue = ((self: Entity, key: string) -> (JsonValue | Entity)?)
    & (<T>(self: Entity, key: string, default: T) -> T)

declare extern type Entity with
    read id: number
    read model: string
    read position: vector
    read rotation: vector
    read velocity: vector
    read tags: { string }
    read frozen: boolean
    read ghost: boolean
    read scorch: number -- experimental
    read enginePower: number -- experimental
    read engineOn: boolean -- experimental
    read mass: number
    read soft: SoftSettings?
    read isRagdoll: boolean
    read bones: { EntityBone }
    read camera: CameraLens?
    read parts: { read [string]: string }
    read partColors: { read [string]: Color }
    read buoyancy: number
    read usable: boolean
    read useText: string?
    read isVehicle: boolean
    read seats: { Seat }
    read wheels: { VehicleWheelState }? -- experimental
    read lights: { [string]: VehicleLightState }? -- experimental
    read attachedTo: Entity?
    read attachedBone: string?
    read mod: string?
    read kind: string? -- experimental
    read owner: Player?
    read light: EntityLight?
    read bounds: { center: vector, size: vector }
    read color: Color?
    read material: MaterialPreset?
    read valueChanged: Signal<string, (JsonValue | Entity)?, (JsonValue | Entity)?>
    function isValid(self): boolean
    -- getValue(key, default) gives default when nothing is there or the value is another type
    -- (a table default takes any table). getEntity(key) gives the entity a value holds, or nil.
    read getValue: EntityGetValue
    function getEntity(self, key: string): Entity?
    function valueKeys(self): { string }
    function getBone(self, name: string): EntityBone?
    function pointPosition(self, name: string): vector -- experimental
    function getPose(self): Pose?
    function restPose(self): Pose?
    function getShapes(self): { [string]: number }
    function getBoneScales(self): { [string]: number }
    function hasTag(self, tag: string): boolean
    function toWorld(self, localPoint: vector): vector
    function toLocal(self, worldPoint: vector): vector
    function toWorldDirection(self, localDirection: vector): vector
    function toLocalDirection(self, worldDirection: vector): vector
    function jiggle(self, bone: string, options: JiggleOptions?): () -- client
    function setHighlight(self, options: HighlightOptions?): () -- experimental -- client
    function getHighlight(self): HighlightOptions? -- experimental -- client
    function jiggleCollider(self, bone: string, shape: JiggleCollider?): () -- client
    function wobble(self, part: string, options: WobbleOptions?): () -- client
end

--- How a highlight looks (entity:setHighlight): its color, an outline (on unless outline is
--- false), how much the color fills the shape, from 0 (the default) to 1, and whether it shows
--- through walls.
export type HighlightOptions = { -- experimental
    read color: Color, -- experimental
    read outline: boolean?, -- experimental
    read fill: number?, -- experimental
    read throughWalls: boolean?, -- experimental
}

--- How fadeOut fades: "fade" (the default) goes see-through, and "dissolve" burns away with an
--- edge glowing in color.
export type FadeOptions = { -- experimental
    read style: ("fade" | "dissolve")?, -- experimental
    read color: Color?, -- experimental
}

--- A mark on the ground (Decals.add): its shape, where it is, its size (radius for a circle, ring,
--- or cone; width for a ring's band, a box, or a line; length for a box or a line), a cone's spread
--- in degrees, which way it faces (degrees about up, 0 toward -z), its color, how long a brighter
--- fill takes to grow across it, and how long it lasts.
export type DecalOptions = { -- experimental
    read shape: ("circle" | "ring" | "cone" | "box" | "line")?, -- experimental
    read position: vector, -- experimental
    read normal: vector?, -- experimental
    read radius: number?, -- experimental
    read width: number?, -- experimental
    read length: number?, -- experimental
    read spread: number?, -- experimental
    read facing: number?, -- experimental
    read color: Color?, -- experimental
    read fillSeconds: number?, -- experimental
    read duration: number?, -- experimental
}

--- A mark Decals.add made.
declare extern type Decal with -- experimental
    read id: number -- experimental
    function destroy(self): () -- experimental
    function isValid(self): boolean -- experimental
end

--- Values for a mod shader's uniforms (Materials.useShader), by uniform name: a number for a float
--- or an int, a boolean for a bool (sent as 1 or 0), a vector for a vec3, a Color for a vec4, and a
--- picture's path in a mod ("assets/textures/noise.png", or "other_mod:assets/...") for a sampler2D.
export type ShaderParameters = { [string]: number | boolean | vector | Color | string } -- experimental

export type WeaponSlot = "primary" | "secondary" | "melee" | "tool" | "utility" | string

export type WeaponInSlot = {
    read slot: WeaponSlot,
}
export type FireMode = "semi" | "auto" | "burst"

export type RecoilSettings = {
    read kick: number?,
    read sideways: number?,
    read recovery: number?,
    read recoveryDelay: number?,
}

export type GunRecoilSettings = {
    read pitch: number?,
    read yaw: number?,
    read roll: number?,
    read kickback: number?,
    read rise: number?,
    read whileAiming: number?,
    read speed: number?,
}

export type MeleeSettings = {
    read range: number?,
    read arc: number?,
    read damage: number?,
    read push: number?,
    read blowSeconds: number?,
    read missSeconds: number?,
    read hitKick: number?,
    read animation: string?,
}

-- Reload times for the cases a gun's animations play. Shells win, then lowAmmo, then byMissing.
-- byMissing lists the seconds with 1, 2, 3, ... rounds missing. lowAmmo is a reload with rounds
-- left but fewer than below.
export type ReloadCaseSettings = {
    read byMissing: { number }?,
    read lowAmmo: { read below: number, read seconds: number }?,
    read shells: ShellReloadSettings?,
}

-- A reload that loads one round per loop: the start (startSeconds, or emptyStartSeconds when the
-- gun is empty, which loads the first round), a loop for each round after, then the finish.
export type ShellReloadSettings = {
    read startSeconds: number,
    read emptyStartSeconds: number,
    read loopSeconds: number,
    read finishSeconds: number,
}

export type WeaponDefinition = {
    read name: string,
    read title: string?,
    read slotNumber: number?,
    read priority: number?,
    read slot: WeaponSlot,
    read model: string?,
    read viewModel: string?,
    read arms: string?,
    read feel: string?,
    read magazineSize: number?,
    read reserveAmmo: number?,
    read fireMode: FireMode?,
    read fireModes: { FireMode }?,
    read burstRounds: number?,
    read charge: ChargeSettings?,
    read kind: ("weapon" | "tool")?,
    read roundsPerMinute: number?,
    read damage: number?,
    read range: number?,
    read spread: number?,
    read reloadSeconds: number?,
    read emptyReloadSeconds: number?,
    read reloadCases: ReloadCaseSettings?,
    read cycleSeconds: number?,
    read drawSeconds: number?,
    read equipSeconds: number?,
    read holsterSeconds: number?,
    read quickSwitchSeconds: number?,
    read aimZoom: number?,
    read recoil: RecoilSettings?,
    read gunRecoil: GunRecoilSettings?,
    read melee: MeleeSettings?,
    read sounds: { [string]: string }?,
    read animations: { [string]: string }?,
    read attachmentSlots: { string }?,
    read tags: { string }?,
    read hold: string?,
    read magazineNode: string?,
    read magazineInHand: MagazineInHandSettings?,
    read positions: WeaponPositionSettings?,
    read mounts: { [string]: vector }?,
    read effects: WeaponEffectSettings?,
    read viewMotion: ViewMotionSettings?,
}

export type ViewMotionSettings = {
    read aimPosition: vector?,
    read lowered: vector?,
    read swing: vector?,
    read swingSeconds: number?,
    read aimSpeed: number?,
    read lowerSpeed: number?,
}

export type WeaponPositionSettings = {
    read holdOffset: { read position: vector?, read rotation: vector? }?,
    read aimPoint: vector?,
    read muzzlePoint: vector?,
    read ejectPoint: vector?,
}

export type WeaponEffectSettings = {
    read muzzle: string?,
    read casing: string?,
    read impact: string?,
}

export type HoldDescriptor = {
    read name: string,
}

export type Realm = "server" | "client"

export type HoldDefinition = {
    read name: string,
    read arms: string,
    read feel: string?,
    read animations: { [string]: string }?,
    read gripPoint: vector?,
    read magazineInHand: MagazineInHandSettings?,
}

-- The share of each reload clip, from 0 to 1, that the left hand carries the magazine for, as
-- { from, to }.
export type MagazineInHandSettings = {
    read reload: { number }?,
    read reloadEmpty: { number }?,
}

export type BeamStyle = "lightning" | "laser" | "rope"

export type BeamOptions = {
    read style: BeamStyle?,
    read sag: number?,
    read width: number?,
    read duration: number?,
    read brightness: number?,
    read color: Color?,
    read reach: number?,
}

export type ChargeSettings = {
    read seconds: number?,
    read minCharge: number?,
    read whenFull: boolean?,
}

export type WeaponDescriptor = {
    read name: string,
    read title: string,
    read slotNumber: number,
    read priority: number,
    read id: string,
    read slot: WeaponSlot,
    read model: string?,
    read viewModel: string?,
    read arms: string?,
    read feel: string?,
    read magazineSize: number,
    read reserveAmmo: number,
    read fireMode: FireMode,
    read fireModes: { FireMode },
    read burstRounds: number,
    read charge: { read seconds: number, read minCharge: number, read whenFull: boolean }?,
    read roundsPerMinute: number,
    read damage: number,
    read range: number,
    read spread: number,
    read reloadSeconds: number,
    read emptyReloadSeconds: number,
    read reloadCases: {
        read byMissing: { number },
        read lowAmmo: { read below: number, read seconds: number }?,
        read shells: ShellReloadSettings?,
    }?,
    read cycleSeconds: number,
    read drawSeconds: number,
    read equipSeconds: number?,
    read holsterSeconds: number,
    read quickSwitchSeconds: number,
    read aimZoom: number,
    read recoil: { read kick: number, read sideways: number, read recovery: number, read recoveryDelay: number },
    read gunRecoil: {
        read pitch: number,
        read yaw: number,
        read roll: number,
        read kickback: number,
        read rise: number,
        read whileAiming: number,
        read speed: number,
    }?,
    read melee: {
        read range: number,
        read arc: number,
        read damage: number,
        read push: number?,
        read blowSeconds: number,
        read missSeconds: number,
        read hitKick: number,
        read animation: string?,
    }?,
    read sounds: { [string]: string },
    read animations: { [string]: string },
    read attachmentSlots: { string },
    read tags: { string },
}

export type AttachmentDefinition = {
    read name: string,
    read slot: string,
    read model: string?,
    read spreadMultiplier: number?,
    read recoilMultiplier: number?,
    read damageMultiplier: number?,
    read rangeMultiplier: number?,
    read magazineSize: number?,
    read aimZoom: number?,
    read aimPoint: vector?,
    read magnification: number?,
}

export type AttachmentDescriptor = {
    read name: string,
    read id: string,
    read slot: string,
    read model: string?,
    read spreadMultiplier: number,
    read recoilMultiplier: number,
    read damageMultiplier: number,
    read rangeMultiplier: number,
    read magazineSize: number,
    read aimZoom: number,
    read aimPoint: vector?,
    read magnification: number?,
}

declare extern type Weapon with
    read name: string
    read title: string
    read slotNumber: number
    read priority: number
    read id: string
    read slot: WeaponSlot
    read ammo: number
    read reserveAmmo: number
    read magazineSize: number
    read fireMode: FireMode
    read charge: number
    read isActive: boolean
    read attachments: { [string]: string }
    read tags: { string }
    function isValid(self): boolean
end

export type WeaponSlots = {
    read primary: Weapon?,
    read secondary: Weapon?,
    read melee: Weapon?,
}

-- matchId names a player for this match only: a new match, or leaving and joining again, gives
-- them a new one. serverId names them on this server, the same every match and every visit, and
-- differently on every other server: keep what a player's game remembers about others by it. It's
-- nil for players with no account, like those a mod made, and for the host's own player until
-- others can join. To know someone on every server, the server uses accountId. On players'
-- games, shownName is the name to show: "Player 3", or "You", while streamer mode is on.
declare extern type Player extends Entity with
    read name: string
    read shownName: string -- client
    read matchId: string
    read serverId: string?
    read userId: string -- deprecated: use matchId
    read health: number
    read maxHealth: number
    read isAlive: boolean
    read isBot: boolean
    read bind: PlayerBindings
    read healthChanged: Signal<number, number>
    -- Fires when a weapon is given or taken; read inventory then. A player's game hears its own.
    read inventoryChanged: Signal<>
    -- Fires when the player sits, stands, or moves seat, with the vehicle or nil.
    read seatChanged: Signal<Entity?>
    read walkSpeed: number
    read runSpeed: number
    read crouchSpeed: number
    read jumpHeight: number
    read swimSpeed: number
    read moveMode: string? -- experimental
    read isCrouching: boolean
    read lean: number
    read isOnGround: boolean
    read waterLevel: number
    read isSwimming: boolean
    read isClimbing: boolean -- experimental
    function limit(self, name: string): number -- experimental -- client
    read isOutOfSight: boolean
    read isSpectating: boolean
    read isMoving: boolean
    read watching: Player?
    read lookDirection: vector
    read eyePosition: vector
    read seat: Entity?
    read seatNumber: number?
    read moveInput: MoveInput
    read weapons: WeaponSlots -- deprecated: use inventory or weaponsIn(slot)
    read inventory: { Weapon }
    read activeWeapon: Weapon?
    function weaponsIn(self, slot: WeaponSlot): { Weapon }
    function hasWeapon(self, weapon: Weapon | WeaponDescriptor | string): boolean
    -- Roles say what someone is (VIP, builder, a mod's "rp:police"), beside their rank. A
    -- player's game sees everyone's public roles and its own player's private ones.
    read roles: { RoleGrant }
    function hasRole(self, role: string): boolean
    -- Permissions.has with a shorter name. On a player's game, only about LocalPlayer and
    -- with no target, for menus: the server checks every request again.
    function can(self, permission: string | PermissionDescriptor, target: Player?): boolean
    -- Staff powers every game shows: noclip flies through walls (barriers still stop it), and
    -- god takes no harm. Every player's game sees a noclipping body see-through with "staff
    -- noclip" over it, and "god" over a god's head, unless staffPowersShown is false; then only
    -- their own game knows. The server sets them.
    read noclip: boolean
    read god: boolean
    read staffPowersShown: boolean
    -- Freedoms are what a player may do to themselves, like flying through walls ("noclip") or
    -- turning off damage ("god"): the server chooses who may (Freedoms). canUse gives whether
    -- this player may, and why not ("Noclip isn't allowed here.").
    -- usesFreedom gives whether they are now. A player's game knows canUse for LocalPlayer
    -- only, and usesFreedom for everyone the server shows it (server.toml's freedom_marks).
    function canUse(self, freedom: string): (boolean, string?)
    function usesFreedom(self, freedom: string): boolean
end

-- One role a player holds. expiresAt is a time from os.time(), nil for good. source says where
-- it came from: "file" (admin.toml), "game" (given in the game), or "mod:" and the mod's id.
export type RoleGrant = {
    read role: string,
    read title: string,
    read color: Color?,
    read badge: string?,
    read isPublic: boolean,
    read expiresAt: number?,
    read by: string,
    read source: string,
}

declare extern type Joint with
    read id: number
    read kind: JointKind
    read first: Entity
    read second: Entity
    read firstBone: EntityBone?
    read secondBone: EntityBone?
    read length: number?
    function isValid(self): boolean
end

export type PlayerRegistry<P> = {
    all: () -> { P },
    get: (matchId: string) -> P?,
    fromEntity: (entity: Entity) -> P?,
    count: () -> number,
    inRadius: (center: vector, radius: number) -> { P },
    each: (callback: (player: P) -> ()) -> Connection,
    setBodyModel: (model: string) -> (),
    getBodyModel: () -> string, -- experimental
    setMoveSounds: (sounds: MoveSoundSettings) -> (),
}

export type MoveSoundSettings = {
    read walk: string?,
    read run: string?,
    read jump: string?,
    read land: string?,
    read walkStepSeconds: number?,
    read runStepSeconds: number?,
    read crouchVolume: number?,
}

export type MoveSounds = MoveSoundSettings -- deprecated: use MoveSoundSettings

export type EntityRegistry<E, T = Entity> = {
    get: (id: number) -> E?,
    all: () -> { E },
    count: () -> number,
    ownedBy: (player: Player) -> { E },
    inRadius: (center: vector, radius: number) -> { E },
    withTag: (tag: string) -> { E },
    attachedTo: (target: T) -> { E },
    cameras: () -> { E },
}

-- One part of a model (models.toml's parts): its name, the choices it has, and the one a new
-- entity or body starts with.
export type ModelPartDescriptor = {
    read name: string,
    read choices: { string },
    read default: string,
}

-- Models on both sides: its names, and what's known about one, or nil when no loaded mod has
-- it. Players' games also give its bones and clips.
--- One mesh of a model built in Luau (Models.define): its corners, its triangles as 1-based
--- indices into vertices in threes, wound counter-clockwise seen from outside, a texture coordinate
--- for each corner (x and y), and its color and look.
export type ModelMeshDefinition = { -- experimental
    read vertices: { vector }, -- experimental
    read triangles: { number }, -- experimental
    read uvs: { vector }?, -- experimental
    read color: Color?, -- experimental
    read material: MaterialPreset?, -- experimental
}

--- A model built in Luau (Models.define): 1 to 16 meshes, its collision (the same kinds as
--- models.toml, "convex" by default), its mass in kilograms (from its size by default), its surface,
--- and whether its normals are smooth rather than flat.
export type ModelDefinition = { -- experimental
    read meshes: { ModelMeshDefinition }, -- experimental
    read collision: ("box" | "convex" | "full_convex" | "cylinder" | "exact" | "none")?, -- experimental
    read mass: number?, -- experimental
    read surface: string?, -- experimental
    read smooth: boolean?, -- experimental
}

--- A named spot on a model (Models.points): the bone it rides on, or nil for the model itself, and
--- where it sits and how it's turned from there, in meters and degrees.
export type ModelPoint = { -- experimental
    read bone: string?, -- experimental
    read offset: vector, -- experimental
    read rotation: vector, -- experimental
}

export type ModelLookup<D> = {
    names: (filter: { read kind: ("rig" | "prop")? }?) -> { string },
    get: (name: string) -> D?,
    define: (name: string, definition: ModelDefinition) -> string, -- experimental
    points: (model: string) -> { [string]: ModelPoint }, -- experimental
}

export type RaycastOptions = {
    read range: number?,
    read ignore: { read Entity | Player }?,
    read withTag: string?,
}

export type RaycastHit<E = Entity> = {
    read entity: E?,
    read point: vector,
    read normal: vector,
    read distance: number,
    read bone: string?,
    read wheel: number?, -- experimental
    read surface: string?,
}

--- A wheel's tyre: whole, flat (let down, riding just above its rim), or rim (the tyre gone).
export type VehicleTyre = "whole" | "flat" | "rim" -- experimental

--- One of a vehicle's wheels (entity.wheels): where it's mounted, in the vehicle's own space, how
--- big it is now (smaller when flat), its tyre, and whether that tyre is anything but whole.
export type VehicleWheelState = { -- experimental
    read position: vector, -- experimental
    read radius: number, -- experimental
    read isFlat: boolean, -- experimental
    read tyre: VehicleTyre, -- experimental
    read inContact: boolean?, -- experimental
    read slip: number?, -- experimental
    read surface: string?, -- experimental
    read turnsPerSecond: number, -- experimental
}

--- One of a vehicle's lights, by its name in models.toml: whether it's on, whether it's broken
--- (dark even when on), and its flash, the seconds it spends on then off, if it flashes.
export type LightFlash = { [number]: number, phase: number? } -- experimental

export type VehicleLightState = { -- experimental
    read on: boolean, -- experimental
    read broken: boolean, -- experimental
    read flash: { number }?, -- experimental
    read flashSeconds: number?, -- experimental
    read phase: number?, -- experimental
    read lit: boolean, -- experimental
}

--- A shape for Physics.cast and Physics.overlap: a box of that size, a sphere of that radius, or a
--- capsule of that radius and height, turned by rotation (degrees).
export type PhysicsShape = { -- experimental
    read box: vector?, -- experimental
    read sphere: number?, -- experimental
    read capsule: number?, -- experimental
    read height: number?, -- experimental
    read rotation: vector?, -- experimental
}

--- What a shape swept by Physics.cast hit first: the entity (nil for the map), the point and the
--- normal of the touch, how far along the sweep it got (0 to 1), and where the shape stopped.
export type ShapeHit<E = Entity> = { -- experimental
    read entity: E?, -- experimental
    read point: vector, -- experimental
    read normal: vector, -- experimental
    read fraction: number, -- experimental
    read position: vector, -- experimental
}

-- A ray: where it starts, which way it goes, and how far (Physics.raycasts), or the ray under a
-- point on the screen (Cameras.toWorld).
export type Ray = {
    read origin: vector,
    read direction: vector,
    read range: number?,
}

export type PhysicsQueries<E = Entity> = {
    raycast: (origin: vector, direction: vector, options: RaycastOptions?) -> RaycastHit<E>?,
    overlapSphere: (center: vector, radius: number) -> { E },
    raycasts: (rays: { Ray }, ignore: { E }?) -> { RaycastHit<E> | false }, -- experimental
    cast: (shape: PhysicsShape, from: vector, to: vector, options: { read ignore: { E }? }?) -> ShapeHit<E>?, -- experimental
    overlap: (shape: PhysicsShape, position: vector, options: { read ignore: { E }? }?) -> { E }, -- experimental
}

export type CommonEvents = {
    Update: Signal<number>,
    FixedUpdate: Signal<number>,
    SpawnlistChanged: Signal<>,
}

export type PayloadFieldType =
    | "number" | "number?" | "{number}" | "{number}?"
    | "string" | "string?" | "{string}" | "{string}?"
    | "boolean" | "boolean?" | "{boolean}" | "{boolean}?"
    | "vector" | "vector?" | "{vector}" | "{vector}?"
    | "color" | "color?" | "{color}" | "{color}?"
    | "entity" | "entity?" | "{entity}" | "{entity}?"
    | "player" | "player?" | "{player}" | "{player}?"
export type NetDescriptor<T> = {
    read name: string,
    read shape: MessageShape,
    read validate: (payload: T) -> boolean,
    read maxPerSecond: number, -- experimental
    read unreliable: boolean, -- experimental
}

--- Net.define's options: how many times a second each player may send the event (1 to 120,
--- 30 by default), and whether it's sent unreliably, for frequent updates where only the newest
--- counts.
export type NetOptions = { -- experimental
    read maxPerSecond: number?, -- experimental
    read unreliable: boolean?, -- experimental
}

export type NetDefinitions = {
    define: <T>(name: string, shape: MessageShape, options: NetOptions?) -> NetDescriptor<T>,
}

-- A Net payload's or a message's fields: a field word, a table of fields, or a list holding one
-- table of fields.
export type MessageShape = { read [string]: PayloadFieldType | MessageShape | { MessageShape } }

export type MessageHandler<T> = (data: T, fromMod: string) -> ()

export type MessageDescriptor<T> = {
    read topic: string,
    read shape: MessageShape,
    read validate: (data: T) -> boolean,
}

-- A setting's range: min, max, or both. A range for a list holds every number in it.
export type SettingRange = {
    read min: number?,
    read max: number?,
}

-- ranges names a number setting, or one inside a table with a dot ("offset.x"). changed gets the
-- names of the settings each post changed.
export type TakeSettingsOptions = {
    read ranges: { read [string]: SettingRange }?,
    read changed: ((names: { string }) -> ())?,
}

export type SpawnRestriction = {
    read accounts: { string }?,
    read permission: (PermissionDescriptor | string)?,
    read values: { [string]: { string } }?,
    read users: { string }?, -- deprecated: use accounts
}

export type SpawnItemDefinition = {
    read id: string?,
    read category: string,
    read name: string,
    read tab: string?,
    read spawns: string?,
    read ragdoll: boolean?,
    read parts: { read [string]: string }?,
    read partColors: { read [string]: Color }?,
    read gives: (WeaponDescriptor | string)?,
    read attachments: { read [string]: AttachmentDescriptor | string }?,
    read restrictTo: SpawnRestriction?,
    read previewModel: string?,
}

export type SpawnItem = {
    read id: string,
    read category: string,
    read name: string,
    read tab: string?,
    read spawns: string?,
    read ragdoll: boolean,
    read parts: { read [string]: string }?,
    read partColors: { read [string]: Color }?,
    read gives: string?,
    read attachments: { [string]: string }?,
    read isRestricted: boolean,
    read previewModel: string?,
}

--- A body's rig (Animation.rigOf): the name of the skeleton it's on ("standard", "mixamo",
--- "unreal5", "meshy", "rigify", "vroid", or one a mod defined), and which of its bones is each bone of the
--- standard humanoid, like bones.LeftHand == "hand_l".
export type AnimationRig = { -- experimental
    read name: string, -- experimental
    read bones: { read [string]: string }, -- experimental
}

--- One setting on a tool's card in the tool menu (Tools.define): a number from min to max in steps
--- of step, with a unit; a switch; a choice from options (its value counts from 1); or a key.
export type ToolSetting = { -- experimental
    read id: string, -- experimental
    read title: string, -- experimental
    read kind: ("number" | "switch" | "choice" | "key" | "text" | "color")?, -- experimental
    read alpha: boolean?, -- experimental
    read min: number?, -- experimental
    read max: number?, -- experimental
    read step: number?, -- experimental
    read unit: string?, -- experimental
    read default: (number | boolean | string)?, -- experimental
    read options: { string }?, -- experimental
    read help: string?, -- experimental
    read maxTitle: string?, -- experimental
}

--- A tool for the tool gun, as Tools.all lists it: its full name, what the tool menu shows, how
--- many things a use catches, what it aims at, whether it has a right click, and its settings.
export type ToolDescriptor = { -- experimental
    read name: string, -- experimental
    read title: string, -- experimental
    read category: string, -- experimental
    read hint: string, -- experimental
    read catches: number, -- experimental
    read aims: "entities" | "anything", -- experimental
    read hasRightClick: boolean, -- experimental
    read settings: { ToolSetting }, -- experimental
    read note: string?, -- experimental
    read permission: string?, -- experimental
    read order: number, -- experimental
}

--- A tool for the tool gun (Tools.define): what the tool menu shows, and how it catches. catches
--- is how many things a use takes, 1 (a whip) to 8 (a lasso); aims "entities" catches only things,
--- "anything" (the default) the world too; rightClick says it does something on a right click.
export type ToolDefinition = { -- experimental
    read title: string, -- experimental
    read category: string?, -- experimental
    read hint: string?, -- experimental
    read catches: number?, -- experimental
    read aims: ("entities" | "anything")?, -- experimental
    read rightClick: boolean?, -- experimental
    read settings: { ToolSetting }?, -- experimental
    read note: string?, -- experimental
    read permission: string?, -- experimental
    read order: number?, -- experimental
}

--- Tools for the tool gun, on both sides. define adds one under the mod's id; run it in shared/ so
--- players' games list it in the tool menu. all lists them.
export type SharedTools = { -- experimental
    define: (name: string, definition: ToolDefinition) -> string, -- experimental
    all: () -> { ToolDescriptor }, -- experimental
}

--- A way of moving (Movement.defineMode). Every field is optional; one left out moves as walking
--- does. gravityScale goes from -10 to 10, airControl from 0 to 1, airJumps from 0 to 10, and the
--- speeds, accelerations, friction, and jumpHeight from 0 to 100. fly moves along the look at
--- flySpeed; collide = false (noclip) passes through walls and needs fly.
export type MoveModeDefinition = { -- experimental
    read gravityScale: number?, -- experimental
    read groundAcceleration: number?, -- experimental
    read airAcceleration: number?, -- experimental
    read airControl: number?, -- experimental
    read friction: number?, -- experimental
    read maxFallSpeed: number?, -- experimental
    read jumpHeight: number?, -- experimental
    read airJumps: number?, -- experimental
    read swimSpeed: number?, -- experimental
    read fly: boolean?, -- experimental
    read flySpeed: number?, -- experimental
    read collide: boolean?, -- experimental
    read move: string?, -- experimental
    read keys: { string }?, -- experimental
    read numbers: { read [string]: number }?, -- experimental
}

--- What a mode's own move gets each step (MoveModeDefinition.move), and keeps: its velocity, its
--- numbers, and its air jumps left, which it can change, and where it is, whether it's on the
--- ground, and whether it's crouching, which it can't.
export type MoveState = { -- experimental
    velocity: vector, -- experimental
    numbers: { [string]: number }, -- experimental
    airJumpsLeft: number, -- experimental
    read position: vector, -- experimental
    read isOnGround: boolean, -- experimental
    read isCrouching: boolean, -- experimental
}

--- A player's input for one step of a mode's own move: MoveInput, plus where they look (a unit
--- vector), whether jump was pressed this step, and the mode's keys by action name, held and
--- pressed this step.
export type MoveStepInput = MoveInput & { -- experimental
    read look: vector, -- experimental
    read jumpPressed: boolean, -- experimental
    read held: { read [string]: boolean }, -- experimental
    read pressed: { read [string]: boolean }, -- experimental
}

--- Where Movement.simulate starts: any part of a MoveState. What's left out is zero, false, or the
--- mode's starting numbers.
export type SimulatedMoveState = { -- experimental
    read velocity: vector?, -- experimental
    read numbers: { read [string]: number }?, -- experimental
    read airJumpsLeft: number?, -- experimental
    read position: vector?, -- experimental
    read isOnGround: boolean?, -- experimental
    read isCrouching: boolean?, -- experimental
}

--- One step's input for Movement.simulate: any part of a MoveStepInput. What's left out is 0,
--- false, or empty, and the look is straight ahead, (0, 0, -1).
export type SimulatedMoveInput = { -- experimental
    read forward: number?, -- experimental
    read right: number?, -- experimental
    read jump: boolean?, -- experimental
    read run: boolean?, -- experimental
    read crouch: boolean?, -- experimental
    read look: vector?, -- experimental
    read jumpPressed: boolean?, -- experimental
    read held: { read [string]: boolean }?, -- experimental
    read pressed: { read [string]: boolean }?, -- experimental
}

--- Ways of moving, on both sides. defineMode names one under the mod's id; run it in shared/ so
--- players' games predict it. player.moveMode switches a player to it on the server. simulate runs
--- only a mode's own move over some inputs, without the world, and gives back the state after
--- each, for testing a move.
export type SharedMovement = { -- experimental
    defineMode: (name: string, definition: MoveModeDefinition) -> string, -- experimental
    simulate: (mode: string, state: SimulatedMoveState, inputs: { SimulatedMoveInput }, seconds: number) -> { MoveState }, -- experimental
}

--- One clip in Animation.makeClip's clips: from startSeconds to endSeconds of it (all of it by
--- default), at speed.
export type AnimationClipPart = { -- experimental
    read clip: string, -- experimental
    read startSeconds: number?, -- experimental
    read endSeconds: number?, -- experimental
    read speed: number?, -- experimental
}

--- One key of a bone in Animation.makeClip: at time seconds, turned by turn degrees (x, y, z) from
--- the way the bone sits at rest, and moved by move meters from its rest.
export type AnimationBoneKey = { -- experimental
    read time: number, -- experimental
    read turn: vector?, -- experimental
    read move: vector?, -- experimental
}

--- What Animation.makeClip builds: clips played one after the other (each a name or a part), and
--- keys for bones by their own names or the humanoid's, over those clips or on body's skeleton
--- alone, for duration seconds. looping and markers as in a pack.
export type AnimationClipDefinition = { -- experimental
    read clips: { string | AnimationClipPart }?, -- experimental
    read body: string?, -- experimental
    read keys: { read [string]: { AnimationBoneKey } }?, -- experimental
    read duration: number?, -- experimental
    read looping: boolean?, -- experimental
    read markers: { read [string]: number }?, -- experimental
}

--- What a body plays while it stands, walks, runs, crouches, jumps, falls, lands, swims, sits,
--- drives, or talks, when its own clips have none for it (idle, walk_fwd, jog_fwd, crouch_idle,
--- crouch_fwd, jump, fall, land, swim, swim_idle, sit, drive, talk): each an animation pack's clip,
--- or false for none. walk, run, and crouchWalk take one clip for every direction, or a clip per
--- direction (AnimationMoveDirections). Each starts as the ual base mod's (Idle_Loop, Walk_Fwd_Loop
--- and its sides, Jog_Fwd_Loop and its sides, Crouch_Idle_Loop, Crouch_Fwd_Loop and its sides,
--- Jump_Loop, Jump_Land, Swim_Fwd_Loop, Swim_Idle_Loop, Sitting_Idle_Loop, Driving_Loop,
--- Idle_Talking_Loop). sit and drive move only the back, arms, and head, over the seated legs.
export type AnimationMoveClips = { -- experimental
    read idle: (string | false)?, -- experimental
    read idleVariety: (string | false)?, -- experimental
    read walk: (string | false | AnimationMoveDirections)?, -- experimental
    read run: (string | false | AnimationMoveDirections)?, -- experimental
    read crouchIdle: (string | false)?, -- experimental
    read crouchWalk: (string | false | AnimationMoveDirections)?, -- experimental
    read jump: (string | false)?, -- experimental
    read fall: (string | false)?, -- experimental
    read land: (string | false)?, -- experimental
    read swim: (string | false)?, -- experimental
    read swimIdle: (string | false)?, -- experimental
    read sit: (string | false)?, -- experimental
    read drive: (string | false)?, -- experimental
    read talk: (string | false)?, -- experimental
    read climbIdle: (string | false)?, -- experimental
    read climbUp: (string | false)?, -- experimental
    read climbDown: (string | false)?, -- experimental
    read climbLeft: (string | false)?, -- experimental
    read climbRight: (string | false)?, -- experimental
}

--- A walk, run, or crouched walk's clip for each way a body moves, from where it faces. Any left
--- out stay as they were.
export type AnimationMoveDirections = { -- experimental
    read forward: (string | false)?, -- experimental
    read forwardLeft: (string | false)?, -- experimental
    read left: (string | false)?, -- experimental
    read backLeft: (string | false)?, -- experimental
    read back: (string | false)?, -- experimental
    read backRight: (string | false)?, -- experimental
    read right: (string | false)?, -- experimental
    read forwardRight: (string | false)?, -- experimental
}

--- Animation on both sides. defineRig names a skeleton's bones for the standard humanoid, so clips
--- made on it play on every humanoid body and clips from other rigs play on it; it gives back the
--- rig's name, under the mod's id. makeClip builds a new clip from pack clips and keys, which plays
--- like a pack's, retargeted onto any humanoid body; it gives back the clip's name, under the mod's
--- id. defineMoves names a set of move clips (AnimationMoveClips) that the server can put on one
--- person with Animation.setMoves; any it leaves out are the game's usual ones. It gives back the
--- set's name, under the mod's id. Run all three in shared/ so both sides know them. rigs lists the
--- rigs this game knows.
export type SharedAnimation = { -- experimental
    defineRig: (name: string, bones: { read [string]: string }) -> string, -- experimental
    defineMoves: (name: string, clips: AnimationMoveClips) -> string, -- experimental
    makeClip: (name: string, recipe: AnimationClipDefinition) -> string, -- experimental
    rigs: () -> { string }, -- experimental
}

export type SharedSpawnlist = {
    add: (item: SpawnItemDefinition) -> SpawnItem,
    all: () -> { SpawnItem },
}

export type PermissionDefault = "everyone" | "moderator" | "admin" | "superadmin" | "nobody"

export type PermissionDescriptor = {
    read name: string,
    read description: string,
    read default: PermissionDefault,
    read mod: string,
}

export type StatusStacking = "refresh" | "stack" | "extend" | "keep"

-- A status as Status.define gives it back: its full name, and the definition as the game keeps it.
export type StatusDescriptor = {
    read name: string,
    read mod: string,
    read duration: number,
    read stacking: StatusStacking,
    read maxStacks: number,
    read tickSeconds: number?,
    read visibleTo: ValueVisibility,
}

export type UndoEntry = {
    read text: string,
    read action: string?,
    read id: number,
    read addedAt: number,
}

export type RequestAnswer = {
    read allowed: boolean,
    read reason: string?,
    read ran: number?, -- experimental
    read refused: number?, -- experimental
}

export type WeaponsService = {
    define: (definition: WeaponDefinition) -> WeaponDescriptor,
    get: (name: string) -> WeaponDescriptor?,
    defineAttachment: (definition: AttachmentDefinition) -> AttachmentDescriptor,
    getAttachment: (name: string) -> AttachmentDescriptor?,
    defineHold: (definition: HoldDefinition) -> HoldDescriptor,
    setSlotStyle: (style: WeaponSlotStyle) -> (),
    getSlotStyle: () -> WeaponSlotStyle,
    getSlots: () -> { WeaponSlotRule },
}

export type WeaponSlotRule = {
    read name: WeaponSlot,
    read holds: number,
}

export type WeaponSlotStyle = "numbers" | "categories"

export type WeaponAction = "fire" | "aim" | "use" | "reload"

export type PlayerView = Player -- deprecated: use Player

export type GameModeDescriptor = {
    read id: string,
    read name: string,
    read description: string,
    read rating: AgeRating?,
    read authors: { string },
    read picture: string?,
    read maps: { string },
    read needs: { string },
    read fillsWithBots: boolean,
    read defaultMap: string?,
    read partOf: string?,
    read category: string?,
    read settings: { ModeSetting },
}

export type ModeSettingKind = "number" | "switch" | "choice" | "words"
export type ModeSettingValue = number | boolean | string | { string }

-- One of a game mode's [[setting]]s, from its mod.toml, for a menu to show the host.
export type ModeSetting = {
    read name: string,
    read text: string,
    read kind: ModeSettingKind,
    read default: ModeSettingValue,
    read min: number?,
    read max: number?,
    read step: number?,
    read choices: { string }?,
}

export type BotSkill = "easy" | "normal" | "hard"

-- Bots fill a game's empty places, and play this well. players is how many players they fill
-- the game up to, people included; left out, the game mode decides how many.
export type BotFill = {
    read skill: BotSkill,
    read players: number?,
}

export type MapSky = {
    read top: Color?,
    read horizon: Color?,
    read ground: Color?,
}

export type MapDescriptor = {
    read id: string,
    read name: string,
    read description: string,
    read rating: AgeRating?,
    read authors: { string },
    read picture: string?,
    read madeFor: { string },
    read offers: { string },
    read sky: MapSky,
    read tags: { string },
    read players: MapPlayers?,
    read source: MapSource,
}

-- The size of game a map suits, from players = [fewest, most] in its mod.toml.
export type MapPlayers = {
    read min: number,
    read max: number,
}

export type MapSource = "game" | "installed" | "editor"

export type MapFitKind = "made_for" | "works" | "doesnt_fit"

export type MapFit = {
    read fit: MapFitKind,
    read missing: { string },
}

export type ConsoleCommandOptions = {
    read help: string,
}

export type ConsoleCommandDescriptor = {
    read name: string,
    read help: string,
    read mod: string,
}

-- How often Profiler.startRecording looks at what your scripts are running, in seconds.
export type ProfileRecordingOptions = {
    read everySeconds: number?,
}

-- A line a recording found scripts on: whose it is, where, in which function, and how many
-- samples landed on it.
export type ProfileLine = {
    read mod: string,
    read file: string,
    read name: string,
    read line: number,
    read self: number,
}

-- A function a recording found scripts in: like a line, from the line it starts on, with the
-- samples in its own code (self) and in it and everything it called (total).
export type ProfileFunction = ProfileLine & {
    read total: number,
}

-- What Profiler.samples gives back: how many samples, over how long, whether it's still
-- recording, and the busiest lines (by self) and functions (by total), 200 of each at most.
export type ProfileSamples = {
    read samples: number,
    read seconds: number,
    read recording: boolean,
    read lines: { ProfileLine },
    read functions: { ProfileFunction },
    read blocks: { ProfileBlock },
    read calls: { ProfileCall },
}

-- An engine function called while recording: whose mod called it, its name, like
-- "Entities.spawn" or "ServerEntity.position =" for a field set, how many times, and the
-- seconds they took in all.
export type ProfileCall = {
    read mod: string,
    read name: string,
    read calls: number,
    read seconds: number,
}

-- A block of work timed with Profiler.measure while recording: whose mod, its name, how many
-- times it ran, and the seconds it took in all.
export type ProfileBlock = {
    read mod: string,
    read name: string,
    read calls: number,
    read seconds: number,
}

-- A model's bone and its parent's name, and a clip and how long it runs, as Models.get lists them.
-- A bone's rest is where it sits on its parent and how it's turned there, in the model's own units
-- and degrees.
export type BoneDescriptor = { read name: string, read parent: string?, read restPosition: vector, read restRotation: vector }
export type ClipDescriptor = { read name: string, read duration: number }
