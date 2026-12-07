--!strict

-- ============================================================
-- Toast: what both sides share
-- ============================================================
-- What a toast looks like (LOOK), and a server host's look for every
-- player (LookSent). Toasts themselves come from the engine:
-- Toasts.show on either side, and Events.ToastShown on a player's game.
--
-- Every part of the look is one setting, so a mod or a server host
-- changes one thing without knowing the rest:
--
--   corner        where the stack sits: "bottom_right", "bottom_left",
--                 "top_right", "top_left", "bottom_center", "top_center"
--   x, y          how far in from that corner, in pixels; y = -1 is just
--                 above Base's ammo card, which grows with the HUD text
--   mostShown     how many show at once (a new one pushes the oldest out)
--   width         the widest a toast gets, in pixels, or 0 for 30 times
--                 the text's size; longer words are cut with "…"
--   textSize      in pixels, or 0 for the game's HUD text, which
--                 follows the screen's height (21 at 1080 high)
--   bold          bold text
--   textColor     "#rrggbb" or "#rrggbbaa" ("" for the theme's text)
--   boxColor      the same ("" for the theme's panel, a little see-through)
--   corners       the box's corner radius, in pixels, or -1 for the theme's
--                 (square in the sharp look)
--   padX, padY    room round the words, in pixels, or -1 to go with
--                 the text: three quarters of its size across, and a
--                 quarter above and below, like Garry's Mod's notices
--   gap           room between toasts, in pixels
--   seconds       how long one stays, unless its maker says
--   fadeSeconds   how long it takes to fade in, and to fade out
-- ============================================================

export type Look = {
    corner: string,
    x: number,
    y: number,
    mostShown: number,
    width: number,
    textSize: number,
    bold: boolean,
    textColor: string,
    boxColor: string,
    corners: number,
    padX: number,
    padY: number,
    gap: number,
    seconds: number,
    fadeSeconds: number,
}

-- In the bottom right corner, just above Base's ammo card (32 pixels
-- from the edges, 3.2 times the HUD text tall), stacking upward.
local LOOK: Look = {
    corner = "bottom_right",
    x = 32,
    y = -1,
    mostShown = 3,
    width = 0,
    textSize = 0,
    bold = false,
    textColor = "",
    boxColor = "",
    corners = -1,
    padX = -1,
    padY = -1,
    gap = 6,
    seconds = 4,
    fadeSeconds = 0.3,
}

local RANGES: { [string]: SettingRange } = {
    x = { min = 0, max = 4000 },
    y = { min = -1, max = 4000 },
    mostShown = { min = 1, max = 10 },
    width = { min = 0, max = 4000 },
    textSize = { min = 0, max = 200 },
    corners = { min = -1, max = 100 },
    padX = { min = -1, max = 200 },
    padY = { min = -1, max = 200 },
    gap = { min = 0, max = 200 },
    seconds = { min = 1, max = 60 },
    fadeSeconds = { min = 0, max = 5 },
}

-- The host's look, as JSON: each player's game takes it like any
-- other settings post, so the same checks apply.
local LookSent: NetDescriptor<{ look: string }> = Net.define("toast_look", { look = "string" })

return table.freeze({ LOOK = LOOK, RANGES = RANGES, LookSent = LookSent })
