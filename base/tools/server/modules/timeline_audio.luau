--!strict

-- ============================================================
-- The tool gun: Timeline's sound clips and lip sync
-- ============================================================
-- A shot (server/modules/timelines.luau) can hold sound clips: a
-- sound, the time it starts on the timeline, and how loud. While the
-- shot plays, each clip plays over its own stretch, and one the
-- playhead lands in the middle of starts there (Sounds.play's
-- startAt). Pausing, showing another time, or another shot stops
-- them. Every player hears them, and a replay records them.
--
-- A clip can have a speaker, a ragdoll: while the clip plays, the
-- speaker's jaw opens with how loud the sound is at the playhead
-- (Sounds.loudness), smoothed so it doesn't flicker, and a model
-- with a "jawOpen" shape key opens that too. That's lip sync.
-- ============================================================

local BoneAxes = require("./bone_axes")

export type Clip = {
    sound: string,
    start: number,
    volume: number,
    length: number,
    speaker: ServerEntity?,
    -- While it plays: the sound, and the speaker's smoothed level.
    playing: SoundHandle?,
    level: number,
}

local STEP = 1 / 30 -- seconds for each loudness reading
local GAIN = 3 -- a voice's loudness is small: this much opens the jaw all the way
local FOLLOW = 14 -- how quickly the jaw follows the voice, a second
local JAW_OPEN = 22 -- degrees, as the Face tool opens a jaw wide

local loudnessBySound: { [string]: { number } } = {}

local function loudnessOf(sound: string): { number }
    local known = loudnessBySound[sound]
    if not known then
        local measured, levels = pcall(Sounds.loudness, sound, STEP)
        known = if measured then levels else {}
        loudnessBySound[sound] = known
    end
    return known
end

-- A clip for `sound`, or nil and why not, when there's no such sound
-- or it's made of layers.
local function clipFor(sound: string, start: number, volume: number, speaker: ServerEntity?): (Clip?, string?)
    local measured, length = pcall(Sounds.duration, sound)
    if not measured then
        return nil, tostring(length)
    end
    return {
        sound = sound,
        start = math.max(start, 0),
        volume = math.clamp(volume, 0, 2),
        length = length,
        speaker = speaker,
        playing = nil,
        level = 0,
    }, nil
end

local function isAt(clip: Clip, playhead: number): boolean
    return playhead >= clip.start and playhead < clip.start + clip.length
end

local function stop(clip: Clip)
    if clip.playing then
        clip.playing:stop()
        clip.playing = nil
    end
end

-- The speaker's jaw at `open`, from 0 to 1.
local function openJaw(speaker: ServerEntity, open: number)
    if not speaker:isValid() then
        return
    end
    local axis = BoneAxes.sideToSideIn(speaker.model, "jaw")
    if axis then
        pcall(speaker.setPose, speaker, { jaw = BoneAxes.turnAround(axis, open * JAW_OPEN) }, nil)
    end
    local model = Models.get(speaker.model)
    if model and table.find(model.shapes, "jawOpen") then
        pcall(speaker.setShapes, speaker, { jawOpen = open })
    end
end

-- Every clip stops, and its speaker's jaw shuts.
local function stopAll(clips: { Clip })
    for _, clip in clips do
        stop(clip)
        if clip.speaker and clip.level > 0 then
            clip.level = 0
            openJaw(clip.speaker, 0)
        end
    end
end

-- Each tick while the shot plays: clips start and stop with the
-- playhead, and speakers' jaws follow their voices.
local function play(clips: { Clip }, playhead: number, seconds: number)
    for _, clip in clips do
        local isOn = isAt(clip, playhead)
        if isOn and not (clip.playing and clip.playing:isPlaying()) then
            clip.playing = Sounds.play(clip.sound, { volume = clip.volume, startAt = playhead - clip.start })
        elseif not isOn then
            stop(clip)
        end
        if clip.speaker then
            local levels = loudnessOf(clip.sound)
            local target = if isOn then math.clamp((levels[math.floor((playhead - clip.start) / STEP) + 1] or 0) * GAIN, 0, 1) else 0
            clip.level += (target - clip.level) * math.min(1, seconds * FOLLOW)
            openJaw(clip.speaker, clip.level)
        end
    end
end

-- What the strip shows of each clip.
local function shown(clips: { Clip }): { JsonValue }
    local rows: { JsonValue } = {}
    for _, clip in clips do
        local row: JsonValue = { sound = clip.sound, start = clip.start, length = clip.length, speaks = clip.speaker ~= nil }
        table.insert(rows, row)
    end
    return rows
end

return table.freeze({
    clipFor = clipFor,
    isAt = isAt,
    play = play,
    stopAll = stopAll,
    shown = shown,
})
