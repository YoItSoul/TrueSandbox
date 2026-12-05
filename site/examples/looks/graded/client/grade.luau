--!strict

-- A film's grade over the normal look: a little brighter and more
-- contrasty, warmer and less colorful, with soft bloom, darker
-- corners, fine grain, and black bars for a 2.39 picture.
Looks.set({
    exposure = 0.2,
    contrast = 1.25,
    saturation = 0.8,
    tint = { r = 1, g = 0.93, b = 0.8 },
    bloom = 0.5,
    vignette = 0.45,
    grain = 0.25,
    letterbox = 2.39,
})
