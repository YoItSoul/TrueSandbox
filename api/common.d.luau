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
-- ticksPerSecond(): how many ticks the match runs a second, 60 unless the server's host sets
-- fewer (ticks_per_second in server.toml). Mods only read it. Players' games run at the server's.
-- cooldown(seconds): a wait between turns, for each player or name, on the game's clock.
declare Timers: {
    after: (seconds: number, callback: () -> ()) -> Connection,
    every: (seconds: number, callback: () -> ()) -> Connection,
    now: () -> number,
    ticks: () -> number,
    ticksPerSecond: () -> number,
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
    volume: number -- experimental
    pitch: number -- experimental
    position: vector -- experimental
    read loudness: number -- experimental -- client
    function stop(self): ()
    function isPlaying(self): boolean
    function follow(self, entity: Entity?): () -- experimental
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
    read follow: Entity?, -- experimental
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

-- One part of the engine's work. name is text for people to read, like "Players: movement";
-- the parts and their names change as the engine does, so show them rather than look for one.
-- averageSeconds: its time per tick since the last reset. longestSeconds: its most in one tick.
export type ProfileTiming = {
    read name: string,
    read averageSeconds: number,
    read longestSeconds: number,
    read averageMs: number, -- deprecated: use averageSeconds
    read longestMs: number, -- deprecated: use longestSeconds
}

-- One place in a mod's code that runs: source says what and where, like
-- "Timers.every at server/modules/population.luau:615". Only filled between Profiler.startDetail() and stopDetail().
export type ScriptSourceTiming = {
    read source: string,
    read calls: number,
    read averageSeconds: number,
    read longestSeconds: number,
}

-- averageSeconds: the mod's time per frame since the last reset. longestSeconds: its longest frame.
export type ModProfileTiming = {
    read mod: string,
    read realm: "server" | "client",
    read averageSeconds: number,
    read longestSeconds: number,
    read sources: { ScriptSourceTiming },
    read averageMs: number, -- deprecated: use averageSeconds
    read longestMs: number, -- deprecated: use longestSeconds
}

export type ProfileReport = {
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
}


export type JsonEncodeOptions = {
    read pretty: boolean?,
}

-- encode: an error for values JSON can't hold (functions, entities, NaN, mixed tables).
-- decode: nil and the problem when the text isn't JSON. null becomes nil, every number a number.
declare Json: {
    encode: (value: JsonValue, options: JsonEncodeOptions?) -> string,
    decode: (text: string) -> (JsonValue?, string?),
}
