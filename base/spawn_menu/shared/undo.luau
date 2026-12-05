--!strict

-- The messages undo needs. "Undo my last thing" carries nothing, so
-- there's nothing for a cheating client to fake. "Undo back to this
-- step" names a step by its id from Undo.entriesOf, and the server
-- checks it's one of that player's own newest steps, then undoes
-- them one by one, newest first, the same as pressing Z that many
-- times. The server decides what each step takes back.
local Undo: NetDescriptor<{}> = Net.define("spawn_menu_undo", {})
local UndoTo: NetDescriptor<{ id: number }> = Net.define("spawn_menu_undo_to", { id = "number" })

return table.freeze({ Undo = Undo, UndoTo = UndoTo })
