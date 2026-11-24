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
-- It's a small window in the game's soft look, in the top left
-- corner. It has no buttons, so it never frees the mouse: you can
-- keep playing while you watch the numbers. The tables are in
-- client/modules/timing_table.luau.
-- ============================================================

local TimingTable = require("./modules/timing_table")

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
-- 3. The key, and refreshing
-- ============================================================

local function toggle()
    window.visible = not window.visible
    Profiler.reset()
end

Input.action("profiler").pressed:connect(toggle)
Console.command(
    "profiler",
    { help = "profiler: shows or hides frames per second and what each mod costs" },
    toggle
)

Timers.every(REFRESH_SECONDS, function()
    if window.visible then
        show(Profiler.report())
        Profiler.reset()
    end
end)
