--!strict

require("../shared/modes")

-- The key players pick on the Keys page. The mode reads it by its name.
Input.action("dash", { keys = { "V" }, title = "Dash", category = "Movement" })
