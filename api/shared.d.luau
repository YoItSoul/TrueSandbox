declare Log: LogService
declare Events: CommonEvents
declare Players: PlayerRegistry<Player>
declare Entities: EntityRegistry<Entity>
declare Physics: PhysicsQueries
declare Sounds: SoundPlayer
declare Net: NetDefinitions
declare Spawnlist: SharedSpawnlist
declare Animation: SharedAnimation -- experimental
declare Movement: SharedMovement -- experimental
declare Tools: SharedTools -- experimental
declare Models: ModelLookup<ModelDescriptor>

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

declare Weapons: WeaponsService
