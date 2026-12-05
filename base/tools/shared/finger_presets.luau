--!strict

-- ============================================================
-- The tool gun: Finger's hand shapes
-- ============================================================
-- A hand here is two numbers a finger, in degrees:
--
--   curl     how far the finger bends in toward the palm, from 0
--            (straight) to 100 (tucked in). Its three bones share
--            the bend, the middle one a little more, the way a real
--            finger closes.
--   spread   how far it fans out sideways from its rest, from -20
--            to 20. Plus fans away from the middle finger, so the
--            same number opens a hand on either side.
--
-- The thumb is a finger like the others: its curl takes it in
-- across the palm, and its spread lifts it away from the hand.
--
-- The shapes below are a library to use as they are or start from:
-- each is named for what it shows, so they're easy to find.
--
-- Each preset is plain data, so a mod can read these and make its
-- own. The Finger tool (server/modules/fingers.luau) turns a hand's
-- numbers into turns of its 15 finger bones.
-- ============================================================

export type Finger = "thumb" | "index" | "middle" | "ring" | "pinky"
export type Shape = { curl: number, spread: number }
export type Hand = { [Finger]: Shape }
export type Preset = { name: string, hand: Hand }

local FINGERS: { Finger } = { "thumb", "index", "middle", "ring", "pinky" }

local CURL_RANGE = { 0, 100 }
local SPREAD_RANGE = { -20, 20 }

local function shape(curl: number, spread: number?): Shape
    return { curl = curl, spread = spread or 0 }
end

local function hand(thumb: Shape, index: Shape, middle: Shape, ring: Shape, pinky: Shape): Hand
    return { thumb = thumb, index = index, middle = middle, ring = ring, pinky = pinky }
end

local PRESETS: { Preset } = {
    { name = "Relaxed", hand = hand(shape(15), shape(20), shape(25), shape(30), shape(35)) },
    { name = "Fist", hand = hand(shape(60), shape(95), shape(95), shape(95), shape(95)) },
    { name = "Point", hand = hand(shape(55), shape(0), shape(95), shape(95), shape(95)) },
    { name = "Grip", hand = hand(shape(40, 5), shape(60), shape(62), shape(64), shape(66)) },
    { name = "Open", hand = hand(shape(0, 15), shape(0, 10), shape(0), shape(0, 8), shape(0, 15)) },
    { name = "Peace", hand = hand(shape(60), shape(0, 12), shape(0, 8), shape(95), shape(95)) },
    { name = "Thumbs up", hand = hand(shape(0, 10), shape(95), shape(95), shape(95), shape(95)) },
    { name = "OK", hand = hand(shape(55), shape(70), shape(10, 4), shape(15, 6), shape(20, 12)) },
    { name = "Horns", hand = hand(shape(60), shape(0, 8), shape(95), shape(95), shape(0, 12)) },
    { name = "Call me", hand = hand(shape(0, 15), shape(95), shape(95), shape(95), shape(0, 15)) },
    { name = "Finger gun", hand = hand(shape(0, 10), shape(0), shape(0), shape(95), shape(95)) },
    { name = "Three", hand = hand(shape(60), shape(0, 8), shape(0), shape(0, 6), shape(95)) },
    { name = "Four", hand = hand(shape(70), shape(0, 8), shape(0), shape(0, 6), shape(0, 12)) },
    { name = "Pinch", hand = hand(shape(55), shape(65), shape(25), shape(30), shape(35)) },
    { name = "Claw", hand = hand(shape(30, 10), shape(50, 10), shape(50), shape(50, 8), shape(50, 15)) },
    { name = "Flat", hand = hand(shape(0), shape(0), shape(0), shape(0), shape(0)) },
    { name = "Cupped", hand = hand(shape(25), shape(30), shape(30), shape(30), shape(30)) },
    { name = "Loose fist", hand = hand(shape(40), shape(70), shape(72), shape(74), shape(76)) },
    { name = "Holding a mug", hand = hand(shape(30, 10), shape(55), shape(55), shape(57), shape(60)) },
    { name = "Holding a pencil", hand = hand(shape(35), shape(45), shape(55), shape(75), shape(80)) },
}

-- A hand with every finger as `from` says, or straight where it
-- doesn't, each number kept in its range.
local function handFrom(from: any): Hand
    local made = {}
    for _, finger in FINGERS do
        local given = if type(from) == "table" then from[finger] else nil
        local curl = if type(given) == "table" and type(given.curl) == "number" then given.curl else 0
        local spread = if type(given) == "table" and type(given.spread) == "number" then given.spread else 0
        made[finger] = shape(math.clamp(curl, CURL_RANGE[1], CURL_RANGE[2]), math.clamp(spread, SPREAD_RANGE[1], SPREAD_RANGE[2]))
    end
    return made :: Hand
end

return table.freeze({
    FINGERS = FINGERS,
    PRESETS = PRESETS,
    CURL_RANGE = CURL_RANGE,
    SPREAD_RANGE = SPREAD_RANGE,
    handFrom = handFrom,
})
