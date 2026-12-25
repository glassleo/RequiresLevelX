local LL, _, T = {}, ...

LL.enUS = {
    ["Description"] = "Display the required character level in item tooltips even when your character meets the requirement.",
    ["Enable Addon"] = "Enable Requires Level X",
    ["Equippable Items Only"] = "Equippable Items Only",
    ["Equippable Description"] = "Only show the restored level requirement for items that can be equipped. Disable to include consumables and other usable items.",
    ["Equipment Comparison"] = "Equipment Comparison",
    ["Comparison Description"] = "Also restore level requirements on equipment comparison tooltips.",
    ["Required Level Color"] = "Required Level Color",
    ["Color Description"] = "Choose the color of the restored requirement. Normal game requirements are unchanged.",
    ["White"] = "White",
    ["Gold"] = "Gold",
    ["Green"] = "Green",
    ["Blue"] = "Blue",
    ["Tooltip Placement"] = "Tooltip Placement",
    ["Placement Description"] = "Show the restored level at the bottom, or near existing item details and requirements when possible.",
    ["Bottom"] = "Bottom",
    ["Near Item Details"] = "Near Item Details",
}

local L, LD = LL[GetLocale()], LL.enUS
T.L = setmetatable({}, { __index = function(self, key)
    local s = L and L[key] or LD[key] or ("#NOLOC#" .. tostring(key) .. "#")
    self[key] = s
    return s
end, __call = function(self, key)
    return self[key]
end })
