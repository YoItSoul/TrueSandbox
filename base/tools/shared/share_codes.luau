--!strict

-- ============================================================
-- The tool gun: share codes
-- ============================================================
-- A share code is a pose, a hand, a face, a camera's setup, or a
-- whole Timeline shot as a short line of text, to paste in a chat or
-- a forum and put on in someone else's game. Until the Workshop, it's
-- how players trade what they make.
--
-- A code reads like  TS1.face.eJy...  : "TS1" (the code's version),
-- what it is, and the thing itself as JSON, packed small
-- (Text.compress) and written in letters, digits, "-" and "_"
-- (base64url), so it survives being pasted anywhere.
--
-- Codes come from outside, so everything in one is checked where
-- it's put on (server/modules/sharing.luau), like any other input.
-- ============================================================

export type Kind = "pose" | "hand" | "face" | "camera" | "shot"

local VERSION = "TS1"
local KINDS: { [string]: Kind } = { pose = "pose", hand = "hand", face = "face", camera = "camera", shot = "shot" }
local MOST_CODE = 16000 -- letters a code may have: a Net string holds 16 KB
local MOST_TEXT = 200000 -- bytes its JSON may unpack to

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local VALUES: { [number]: number } = {}
for index = 1, #LETTERS do
    VALUES[string.byte(LETTERS, index)] = index - 1
end

-- ============================================================
-- 1. Letters for bytes, and back (base64url, no padding)
-- ============================================================

local function toLetters(data: buffer): string
    local size = buffer.len(data)
    local out = table.create(math.ceil(size / 3) * 4)
    for start = 0, size - 1, 3 do
        local a = buffer.readu8(data, start)
        local b = if start + 1 < size then buffer.readu8(data, start + 1) else 0
        local c = if start + 2 < size then buffer.readu8(data, start + 2) else 0
        local word = a * 65536 + b * 256 + c
        local count = math.min(size - start, 3) + 1
        for slot = 1, count do
            local value = bit32.extract(word, 24 - slot * 6, 6)
            table.insert(out, string.sub(LETTERS, value + 1, value + 1))
        end
    end
    return table.concat(out)
end

-- Up to four letters from `start` as one 24-bit word, and how many
-- letters there were, or nil for a letter that isn't one of ours.
local function wordAt(text: string, start: number): (number?, number)
    local word, count = 0, 0
    for offset = 0, math.min(3, #text - start) do
        local value = VALUES[string.byte(text, start + offset)]
        if value == nil then
            return nil, 0
        end
        word += value * 64 ^ (3 - offset)
        count += 1
    end
    return word, count
end

local function fromLetters(text: string): buffer?
    local length = #text
    if length % 4 == 1 then
        return nil
    end
    local size = math.floor(length * 3 / 4)
    local data = buffer.create(size)
    local written = 0
    for start = 1, length, 4 do
        local word, count = wordAt(text, start)
        if not word then
            return nil
        end
        for slot = 1, count - 1 do
            buffer.writeu8(data, written, bit32.extract(word, 24 - slot * 8, 8))
            written += 1
        end
    end
    return data
end

-- ============================================================
-- 2. Codes
-- ============================================================

-- The code for `data`, or nil and why not, when it's too big to share.
local function encode(kind: Kind, data: JsonValue): (string?, string?)
    local code = `{VERSION}.{kind}.{toLetters(Text.compress(Json.encode(data)))}`
    if #code > MOST_CODE then
        return nil, "That's too big for a share code. Share a shot with fewer things or fewer keys."
    end
    return code, nil
end

-- What a code holds, or nil and a plain reason it can't be read.
local function decode(code: string): (Kind?, any, string?)
    local trimmed = string.match(code, "^%s*(.-)%s*$") or ""
    if #trimmed > MOST_CODE then
        return nil, nil, "That code is too long to be a share code."
    end
    local version, name, body = string.match(trimmed, "^(%w+)%.(%a+)%.([%w%-_]+)$")
    if not version then
        return nil, nil, "That isn't a share code. They start with TS1 and a word, like TS1.pose."
    elseif version ~= VERSION then
        return nil, nil, `That code is from a version of the game this one doesn't read ({version}).`
    end
    local kind = KINDS[name :: string]
    local packed = if kind then fromLetters(body :: string) else nil
    if not kind then
        return nil, nil, `There's no such share code as "{name}". Codes are for poses, hands, faces, cameras, and shots.`
    elseif not packed then
        return nil, nil, "That code is damaged: some of it got lost or changed when it was copied."
    end
    local unpacked, text = pcall(Text.decompress, packed)
    if not unpacked or #text > MOST_TEXT then
        return nil, nil, "That code is damaged: some of it got lost or changed when it was copied."
    end
    local data, problem = Json.decode(text)
    if problem or type(data) ~= "table" then
        return nil, nil, "That code is damaged: some of it got lost or changed when it was copied."
    end
    return kind, data, nil
end

return table.freeze({ encode = encode, decode = decode, MOST_CODE = MOST_CODE })
