--!strict

-- ============================================================
-- Admin: the words for spectating
-- ============================================================
-- An admin can watch a player through their eyes, from behind
-- them, or fly around as a free camera. The engine does the hard
-- part (player:spectate): while spectating, nobody else's game is
-- told where the admin is, nothing can hit them, and their keys
-- only move the camera. Their own game reads LocalPlayer.watching
-- to know whom it shows, so the server only has to hear requests.
-- ============================================================

-- Ask the server to change what you watch:
--   "watch" with matchId   that player
--   "next" / "previous"   the next or previous player you may watch
--   "free"                fly from where you are
--   "stop"                back where you started
local Request: EventDescriptor<{ action: string, matchId: string }> =
    Net.define("admin_spectate", { action = "string", matchId = "string" })

return table.freeze({ Request = Request })
