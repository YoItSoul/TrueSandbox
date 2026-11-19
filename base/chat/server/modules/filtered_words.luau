--!strict

-- ============================================================
-- Chat: words starred out by default
-- ============================================================
-- Swearing and slurs, so chat stays fit for the game's ratings.
-- The filter already catches numbers for letters and stretched
-- letters, but it matches whole words, so other forms of a word
-- are listed too. A server can add its own
-- with Text.addFilteredWords in any server mod.
-- ============================================================

return table.freeze({
    -- Swearing
    "fuck", "fucks", "fucked", "fucker", "fuckers", "fucking", "motherfucker", "shit", "shits",
    "shitty", "bullshit", "bitch", "bitches", "bastard", "bastards", "asshole", "assholes", "dick",
    "dicks", "dickhead", "cock", "cocks", "cunt", "cunts", "pussy", "twat", "wanker", "prick",
    "slut", "sluts", "whore", "whores", "piss", "pissed", "bollocks", "douchebag",
    -- Slurs
    "nigger", "niggers", "nigga", "niggas", "faggot", "faggots", "fag", "fags", "retard", "retards",
    "retarded", "tranny", "trannies", "chink", "chinks", "spic", "spics",
    "kike", "wetback", "gook", "paki", "dyke", "coon", "beaner", "raghead", "towelhead",
    -- Sexual
    "porn", "rape", "rapist", "molest", "pedo", "pedophile", "nudes", "sexting",
})
