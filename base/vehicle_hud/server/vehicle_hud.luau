--!strict

-- This mod's card shows the speed too, so the vehicles mod's own speed
-- card is switched off while this mod runs. A game mode that wants the
-- old card back sends readout = true after this.
Messages.post("vehicles:setup", { readout = false })

return {}
