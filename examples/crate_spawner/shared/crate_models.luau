--!strict

local CrateModels = {
    SMALL = "crate_small",
    LARGE = "crate_large",
}

local allowedModels: { [string]: true } = {
    [CrateModels.SMALL] = true,
    [CrateModels.LARGE] = true,
}

local function isAllowed(model: string): boolean
    return allowedModels[model] == true
end

return table.freeze({
    SMALL = CrateModels.SMALL,
    LARGE = CrateModels.LARGE,
    isAllowed = isAllowed,
})
