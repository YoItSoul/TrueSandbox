--!strict

-- ============================================================
-- The profiler window
-- ============================================================
-- Type `profiler` in the console (the key under Escape), or press
-- the "profiler" key if you gave it one in Settings, Keys, to show
-- or hide it.
-- Twice a second it reads Profiler.report(), shows it, and starts
-- counting again with Profiler.reset(), so each refresh shows the
-- last half second.
--
--   The top:    frames per second, and how many entities,
--               effects, projectiles, and sounds there are.
--   Engine:     the slowest parts of the engine, in milliseconds a
--               tick on average, then the worst single tick.
--   Mods:       each mod's script time, in milliseconds a frame on
--               average, then the worst single frame.
--
--   Record:     records where your game's scripts spend their
--               time (Profiler.startRecording), and shows the
--               busiest functions and lines as a share of the
--               samples, with their mod, file, and line. "Engine
--               calls" swaps those for the engine functions the
--               scripts called and the blocks they timed with
--               Profiler.measure, by time in all and how many
--               times, and "Lines" swaps back. Press Stop to stop;
--               what it found stays until the next recording. It
--               records this game's own scripts: a server records
--               its own.
--
-- It's a small window in the game's soft look, in the top left
-- corner. It never frees the mouse, so you can keep playing while
-- you watch the numbers; press Record while the console is open, or
-- type `profiler_record`. Another mod can show it and record with
-- Messages.post("profiler:show", nil) and
-- Messages.post("profiler:record", { on = true }). The tables are
-- in client/modules/timing_table.luau, samples_table.luau, and
-- calls_table.luau.
-- ============================================================

local TimingTable = require("./modules/timing_table")
local SamplesTable = require("./modules/samples_table")
local CallsTable = require("./modules/calls_table")

local REFRESH_SECONDS = 0.5
local TABLE_WIDTH = 540
local SEPARATOR = "  ·  "

local sizes = UI.getTheme().sizes

-- ============================================================
-- 1. The window
-- ============================================================

local window = UI.panel({
    anchor = "top_left",
    offset = { x = sizes.gapLarge, y = sizes.gapLarge },
    gap = sizes.gapMedium,
    visible = false,
})
local top = UI.panel({ parent = window, layout = "row", gap = sizes.gapLarge })
UI.label({ parent = top, text = "Profiler", role = "heading" })
local speed = UI.label({ parent = top, text = "", verticalAlign = "center" })
local counts = UI.label({ parent = window, text = "", role = "small" })
local tables = UI.panel({ parent = window, layout = "row", gap = sizes.gapHuge })
local engineTable = TimingTable.build(tables, "Engine, per tick", TABLE_WIDTH)
local modTable = TimingTable.build(tables, "Mods, per frame", TABLE_WIDTH)
local recordRow = UI.panel({ parent = window, layout = "row", gap = sizes.gapMedium })
local recordButton = UI.button({ parent = recordRow, text = "Record", style = "quiet" })
local viewButton = UI.button({ parent = recordRow, text = "Engine calls", style = "quiet", visible = false })
local recordLine = UI.label({
    parent = recordRow,
    text = "Record to see which lines of your game's scripts take the time.",
    role = "small",
    verticalAlign = "center",
})
local found = UI.panel({ parent = window, layout = "row", gap = sizes.gapHuge, visible = false })
local functionTable = SamplesTable.build(found, "Functions, with what they call", TABLE_WIDTH)
local lineTable = SamplesTable.build(found, "Lines", TABLE_WIDTH)
local timed = UI.panel({ parent = window, layout = "row", gap = sizes.gapHuge, visible = false })
local isShowingCalls = false
local callTable = CallsTable.build(timed, "Engine calls", TABLE_WIDTH)
local blockTable = CallsTable.build(timed, "Measured blocks", TABLE_WIDTH)

-- ============================================================
-- 2. Showing a report
-- ============================================================

local function countsLine(report: ProfileReport): string
    local count = report.counts
    return table.concat({
        `{count.entities} entities`,
        `{count.effects} effects`,
        `{count.projectiles} projectiles`,
        `{count.sounds} sounds`,
    }, SEPARATOR)
end

local function engineRows(report: ProfileReport): { TimingTable.Row }
    local rows: { TimingTable.Row } = {}
    for _, section in report.sections do
        table.insert(rows, {
            name = section.name,
            averageSeconds = section.averageSeconds,
            longestSeconds = section.longestSeconds,
        })
    end
    return rows
end

local function modRows(report: ProfileReport): { TimingTable.Row }
    local rows: { TimingTable.Row } = {}
    for _, mod in report.mods do
        table.insert(rows, {
            name = `{mod.mod} ({mod.realm})`,
            averageSeconds = mod.averageSeconds,
            longestSeconds = mod.longestSeconds,
        })
    end
    return rows
end

local function show(report: ProfileReport)
    local framesPerSecond = report.framesPerSecond
    local frameMs = 1000 / math.max(framesPerSecond, 1)
    speed.text = string.format("%d fps   %.1f ms a frame", framesPerSecond, frameMs)
    counts.text = countsLine(report)
    engineTable.show(engineRows(report))
    modTable.show(modRows(report))
end

-- ============================================================
-- 3. Recording
-- ============================================================

local function rowsOf(places: { ProfileLine }, counts: (ProfileLine) -> number, samples: number): { SamplesTable.Row }
    local rows: { SamplesTable.Row } = {}
    for _, place in places do
        table.insert(rows, {
            share = counts(place) / math.max(samples, 1),
            mod = place.mod,
            file = place.file,
            line = place.line,
            name = place.name,
        })
    end
    return rows
end

local function showSamples()
    local recorded = Profiler.samples()
    if recorded.samples == 0 and not recorded.recording then
        return
    end
    found.visible = not isShowingCalls
    timed.visible = isShowingCalls
    viewButton.visible = true
    local doing = if recorded.recording then "Recording" else "Recorded"
    recordLine.text = string.format("%s: %d samples over %.1f seconds.", doing, recorded.samples, recorded.seconds)
    local functions: { ProfileLine } = recorded.functions :: any
    functionTable.show(rowsOf(functions, function(place)
        return (place :: ProfileFunction).total
    end, recorded.samples))
    lineTable.show(rowsOf(recorded.lines, function(place)
        return place.self
    end, recorded.samples))
    callTable.show(recorded.calls)
    blockTable.show(recorded.blocks)
end

local function record(isOn: boolean)
    if isOn then
        Profiler.startRecording()
    else
        Profiler.stopRecording()
    end
    recordButton.text = if isOn then "Stop" else "Record"
    showSamples()
end

viewButton.pressed:connect(function()
    isShowingCalls = not isShowingCalls
    viewButton.text = if isShowingCalls then "Lines" else "Engine calls"
    showSamples()
end)

recordButton.pressed:connect(function()
    record(not Profiler.samples().recording)
end)

-- ============================================================
-- 4. The key, and refreshing
-- ============================================================

-- The window is filled again every half second while it shows, and
-- the timer stops while it's hidden.
local refreshTimer: Connection? = nil
local function refreshShown()
    show(Profiler.report())
    Profiler.reset()
    showSamples()
end

local function setShown(isShown: boolean)
    window.visible = isShown
    if isShown and not refreshTimer then
        refreshTimer = Timers.every(REFRESH_SECONDS, refreshShown)
    elseif not isShown and refreshTimer then
        refreshTimer:disconnect()
        refreshTimer = nil
    end
end

local function toggle()
    setShown(not window.visible)
    Profiler.reset()
end

Messages.listen("profiler:show", function()
    setShown(true)
    Profiler.reset()
end)
Messages.listen("profiler:record", function(data: any)
    setShown(true)
    record(type(data) ~= "table" or data.on ~= false)
end)
Console.command("profiler_record", { help = "profiler_record: starts or stops recording where your game's scripts spend their time" }, function()
    setShown(true)
    record(not Profiler.samples().recording)
end)

Input.action("profiler").pressed:connect(toggle)
Console.command(
    "profiler",
    { help = "profiler: shows or hides frames per second and what each mod costs" },
    toggle
)


