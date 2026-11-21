export type LogFunction = (message: string) -> ()

export type LogLine = {
    read index: number,
    read mod: string,
    read level: "info" | "warn" | "error",
    read realm: Realm | "engine",
    read message: string,
}

export type LogService = {
    info: LogFunction,
    warn: LogFunction,
    error: LogFunction,
    since: (index: number?) -> { LogLine },
}

-- now() and ticks(): the game's clock, in seconds and physics ticks since this match began. Only
-- the physics tick moves it. On players' games it's the server's, as its latest update said.
-- cooldown(seconds): a wait between turns, for each player or name, on the game's clock.
declare Timers: {
    after: (seconds: number, callback: () -> ()) -> Connection,
    every: (seconds: number, callback: () -> ()) -> Connection,
    now: () -> number,
    ticks: () -> number,
    cooldown: (seconds: number) -> Cooldown,
}

-- take(key) is true, and starts the wait, when key isn't waiting; false while it is. A player
-- counts as their matchId. A wait is forgotten once it's over.
declare extern type Cooldown with
    function take(self, key: Player | string): boolean
    function secondsLeft(self, key: Player | string): number
end

-- What saving gives back: problem says why it wasn't kept, when something outside the mod's
-- code stopped it (the room other mods share is full, the disk failed); nil when it worked.
export type DataChange = {
    read problem: string?,
}

-- get(key, default) gives default when nothing is saved or the value is another type (a table
-- default takes any table).
declare Storage: {
    get: ((key: string) -> JsonValue?) & (<T>(key: string, default: T) -> T),
    set: (key: string, value: JsonValue?) -> DataChange,
    remove: (key: string) -> (),
}

export type EffectOptions = {
    read scale: number?,
    read normal: vector?,
    read attachTo: Entity?,
    read reach: number?,
}

declare Color: {
    new: (r: number, g: number, b: number, a: number?) -> Color,
    fromHex: (hex: string) -> Color,
}

declare extern type SoundHandle with
    function stop(self): ()
    function isPlaying(self): boolean
end

export type SoundOptions = {
    read volume: number?,
    read pitch: number?,
    read position: vector?,
    read looping: boolean?,
    read travelDelay: boolean?,
    read fullVolumeMeters: number?,
    read channel: ("effects" | "interface" | "music")?,
    read caption: string?,
    read reach: number?,
}

export type SoundPlayer = {
    play: (name: string, options: SoundOptions?) -> SoundHandle,
}

export type SoundMixName = "wide" | "standard" | "night"

export type CurrentSoundMix = {
    read name: SoundMixName | "custom",
    read thresholdDecibels: number,
    read ratio: number,
    read gainDecibels: number,
}

declare Sound: SoundPlayer -- deprecated: use Sounds

declare extern type EffectHandle with
    function stop(self): ()
    function isValid(self): boolean
end

declare extern type BeamHandle extends EffectHandle with
    from: vector
    to: vector
end

declare Effects: {
    beam: (from: vector, to: vector, options: BeamOptions?) -> BeamHandle,
    play: (name: string, at: vector, options: EffectOptions?) -> EffectHandle,
}


export type ModKind = "content" | "addon" | "map" | "game_mode" | "menu"

declare Text: {
    censor: (text: string) -> string,
    isClean: (text: string) -> boolean,
    addFilteredWords: (words: { read string }) -> (),
    removeFilteredWords: (words: { read string }) -> (),
    filteredWords: () -> { string },
}

export type TranslationValues = { read [string]: string | number }

declare Translations: {
    text: (key: string, values: TranslationValues?) -> string,
    language: () -> string,
    languages: () -> { string },
}

declare Mod: {
    isLoaded: (id: string) -> boolean,
    nameOf: (id: string) -> string?,
    read id: string,
    read version: string,
    read kind: ModKind,
    read apiVersion: string,
}

export type NamedMod = {
    read id: string,
    read name: string,
}

export type SessionGameMode = NamedMod & {
    read subName: string?,
    read partOf: NamedMod?,
}

export type SessionDescriptor = {
    read title: string?,
    read gameMode: SessionGameMode,
    read map: NamedMod,
}

declare Game: {
    read apiVersion: string,
    read version: string,
}

-- post, ask, and listen take a topic, or what define gave back for it: then data is checked
-- against its shape and arrives as vectors, entities, and players. Data from another mod that
-- doesn't fit is left out of that listener, with a line in the log naming the mod.
-- takeSettings keeps a table of settings up to date from a topic's posts.
declare Messages: {
    post: ((topic: string, data: JsonValue?) -> ())
        & (<T>(message: MessageDescriptor<T>, data: T) -> ()),
    ask: ((topic: string, data: { [string]: JsonValue }) -> { [string]: JsonValue }?)
        & (<T>(message: MessageDescriptor<T>, data: T) -> T?),
    listen: ((topic: string, handler: MessageHandler<JsonValue?>) -> Connection)
        & (<T>(message: MessageDescriptor<T>, handler: MessageHandler<T>) -> Connection),
    define: <T>(topic: string, shape: MessageShape) -> MessageDescriptor<T>,
    takeSettings: <T>(topic: string, settings: T, options: TakeSettingsOptions?) -> Connection,
}
