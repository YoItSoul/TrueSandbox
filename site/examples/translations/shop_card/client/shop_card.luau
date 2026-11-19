--!strict

-- A shop card in the player's language: the words come from lang/en.toml, or lang/de.toml for
-- a player who picked German.
local card = UI.panel({ anchor = "center", box = "card", gap = 12 })
UI.label({ parent = card, text = Translations.text("menu.title"), role = "heading" })
UI.label({ parent = card, text = Translations.text("crates", { count = 3 }) })
UI.button({ parent = card, text = Translations.text("menu.buy", { item = "Rope" }) })
