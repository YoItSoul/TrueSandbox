--!strict

-- ============================================================
-- The tool gun: share codes, on the server
-- ============================================================
-- The tool card's Share row (client/modules/share_view.luau) asks for
-- a code of what the tool has picked, or sends one a player pasted.
-- Each tool that shares says what its code holds (codeOf) and puts a
-- checked one on (putCode): a pose on the picked ragdoll, a hand on
-- the picked hand, a face on the picked face, a camera's setup on
-- the held camera, and a shot as a new shot in front of you.
--
-- A pasted code is text from anywhere, so the server reads it here
-- (shared/share_codes.luau caps its size and checks its shape), and
-- each tool checks every value in it as it would a click. Whatever
-- goes wrong, the player gets a plain line saying why.
-- ============================================================

local Shared = require("../../shared/tools")
local ShareCodes = require("../../shared/share_codes")
local Posing = require("./posing")
local Fingers = require("./fingers")
local Faces = require("./faces")
local Cameras = require("./cameras")
local Timelines = require("./timelines")

type Sharer = {
    kind: ShareCodes.Kind,
    what: string,
    codeOf: (player: ServerPlayer) -> JsonValue?,
    putCode: (player: ServerPlayer, data: any) -> string?,
    nothing: string,
}

local SHARERS: { [string]: Sharer } = {
    Pose = { kind = "pose", what = "pose", codeOf = Posing.codeOf, putCode = Posing.putCode, nothing = "Pick a ragdoll with Pose first." },
    Finger = { kind = "hand", what = "hand", codeOf = Fingers.codeOf, putCode = Fingers.putCode, nothing = "Pick a hand with Finger first." },
    Face = { kind = "face", what = "face", codeOf = Faces.codeOf, putCode = Faces.putCode, nothing = "Pick a face with Face first." },
    Camera = {
        kind = "camera",
        what = "camera setup",
        codeOf = Cameras.codeOf,
        putCode = Cameras.putCode,
        nothing = "Hold a camera with Camera first: click one to pick it.",
    },
    Timeline = {
        kind = "shot",
        what = "shot",
        codeOf = Timelines.codeOf,
        putCode = Timelines.putCode,
        nothing = "This shot has nothing on it yet. Key something first.",
    },
}

local function tell(player: ServerPlayer, code: string, said: string)
    Net.sendTo(Shared.ShareSaid, player, { code = code, said = said })
end

Net.listen(Shared.ShareCopy, function(player, asked)
    local sharer = SHARERS[asked.tool]
    if not sharer then
        return
    end
    local data = sharer.codeOf(player)
    if data == nil then
        tell(player, "", sharer.nothing)
        return
    end
    local code, problem = ShareCodes.encode(sharer.kind, data)
    if code then
        tell(player, code, `Here's this {sharer.what} as a share code. Press Copy to copy it.`)
    else
        tell(player, "", problem or "")
    end
end)

Net.listen(Shared.SharePaste, function(player, pasted)
    local sharer = SHARERS[pasted.tool]
    if not sharer then
        return
    end
    local kind, data, problem = ShareCodes.decode(pasted.code)
    if not kind then
        tell(player, "", problem or "")
        return
    elseif kind ~= sharer.kind then
        tell(player, "", `That's a {kind} code. Paste it into the card of the tool that makes those.`)
        return
    end
    local ok, said = pcall(sharer.putCode, player, data)
    if not ok then
        Log.warn(`a pasted {kind} code couldn't be put on: {said}`)
        tell(player, "", `That {sharer.what} code couldn't be put on here.`)
    else
        tell(player, "", said or `Pasted the {sharer.what}.`)
    end
end)

return table.freeze({})
