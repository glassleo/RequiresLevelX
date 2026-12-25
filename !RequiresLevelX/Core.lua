local addonName, T = ...

T.defaults = {
    AddonEnabled = true,
    EquippableOnly = true,
    LevelColor = "white",
    Placement = "bottom",
    ComparisonTooltips = true,
}

T.colors = {
    white = { 1, 1, 1 },
    gold = { 1, 0.82, 0 },
    green = { 0.3, 1, 0.3 },
    blue = { 0.4, 0.75, 1 },
}

local function InitializeConfig()
    if type(RequiresLevelXConfig) ~= "table" then
        RequiresLevelXConfig = {}
    end
    for key, default in pairs(T.defaults) do
        if type(RequiresLevelXConfig[key]) ~= type(default) then
            RequiresLevelXConfig[key] = default
        end
    end
    if not T.colors[RequiresLevelXConfig.LevelColor] then
        RequiresLevelXConfig.LevelColor = T.defaults.LevelColor
    end
    if RequiresLevelXConfig.Placement ~= "details" then
        RequiresLevelXConfig.Placement = T.defaults.Placement
    end
end

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function IsComparison(tooltip, name)
    return tooltip == ShoppingTooltip1 or tooltip == ShoppingTooltip2
        or tooltip == ItemRefShoppingTooltip1 or tooltip == ItemRefShoppingTooltip2
        or (name and name:find("ShoppingTooltip", 1, true) ~= nil)
end

-- Post-calls run before the first Show(), so IsShown alone would reject real tooltips.
-- Accept Blizzard's visible tooltip types and anchored addon tooltips, not scan frames.
local function IsDisplayTooltip(tooltip)
    if not tooltip.AddLine or not tooltip.NumLines then return false end
    local name = tooltip.GetName and tooltip:GetName()
    if name and name:lower():find("scan", 1, true) then return false end
    if tooltip.GetAlpha and tooltip:GetAlpha() == 0 then return false end
    if IsComparison(tooltip, name) then
        return RequiresLevelXConfig.ComparisonTooltips
    end
    if tooltip == GameTooltip or tooltip == ItemRefTooltip then return true end
    if tooltip.IsVisible and tooltip:IsVisible() then return true end
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    if not owner or (owner.IsVisible and not owner:IsVisible()) then return false end
    local anchor = tooltip.GetAnchorType and tooltip:GetAnchorType()
    return (anchor and anchor ~= "ANCHOR_NONE")
        or (tooltip.GetNumPoints and tooltip:GetNumPoints() > 0)
end

local function GetItemIdentifier(tooltip, data)
    -- Keep the complete hyperlink whenever possible: variants can have different requirements.
    if not Readable(data.hyperlink) or not Readable(data.guid) or not Readable(data.id) then return end
    if type(data.hyperlink) == "string" and data.hyperlink ~= "" then return data.hyperlink end
    if data.guid and C_Item.GetItemLinkByGUID then
        local link = C_Item.GetItemLinkByGUID(data.guid)
        if Readable(link) and link then return link end
    end
    -- GetItem() describes the primary tooltip, not an appended item.
    if tooltip.GetPrimaryTooltipData and tooltip:GetPrimaryTooltipData() == data and tooltip.GetItem then
        local _, link = tooltip:GetItem()
        if Readable(link) and link then return link end
    end
    if type(data.id) == "number" and data.id > 0 then return data.id end
end

local lineTypes = Enum.TooltipDataLineType
local requirementTypes = Enum.TooltipDataUsageRequirementType

-- Match the localized requirement template, including positional integer placeholders.
local function BuildRequirementPattern()
    local marker = "\001"
    local pattern = ITEM_MIN_LEVEL:gsub("%%%d+%$d", marker):gsub("%%d", marker)
    pattern = pattern:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
    return "^" .. pattern:gsub(marker, "%%d+") .. "$"
end

local function IsRequirementText(text, pattern)
    if not Readable(text) or type(text) ~= "string" then return false end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]+:", ""):gsub("|r", "")
    return text:match(pattern) ~= nil
end

local function HasRequirementInData(data, pattern)
    if not Readable(data.lines) then return true end
    for _, line in ipairs(data.lines or {}) do
        if not Readable(line) then return true end
        if Readable(line.type) and lineTypes.UsageRequirement and line.type == lineTypes.UsageRequirement
            and requirementTypes and Readable(line.requirementType)
            and line.requirementType == requirementTypes.Level then
            return true
        end
        if IsRequirementText(line.leftText, pattern) then return true end
    end
    return false
end

local function HasRenderedRequirement(tooltip, pattern, firstLine)
    local name = tooltip.GetName and tooltip:GetName()
    for i = firstLine or 1, tooltip:NumLines() do
        local fontString = tooltip["TextLeft" .. i] or (name and _G[name .. "TextLeft" .. i])
        if fontString and IsRequirementText(fontString:GetText(), pattern) then return true end
    end
    return false
end

local function GetRequirement(tooltip, data)
    local config = RequiresLevelXConfig
    if not config or not config.AddonEnabled or not Readable(data) or not data then return end
    if not IsDisplayTooltip(tooltip) then return end
    local item = GetItemIdentifier(tooltip, data)
    if not item then return end
    local _, _, _, _, minLevel, _, _, _, equipLoc = C_Item.GetItemInfo(item)
    local playerLevel = UnitLevel("player")
    if not Readable(minLevel) or not Readable(playerLevel) or not Readable(equipLoc) then return end
    if type(minLevel) ~= "number" or minLevel <= 1 or playerLevel < minLevel then return end
    if config.EquippableOnly and (not equipLoc or equipLoc == "") then return end
    local pattern = BuildRequirementPattern()
    if HasRequirementInData(data, pattern) then return end
    return string.format(ITEM_MIN_LEVEL, minLevel), pattern
end

local function AddRequirement(tooltip, text, pattern, firstLine)
    if HasRenderedRequirement(tooltip, pattern, firstLine) then return end
    local color = T.colors[RequiresLevelXConfig.LevelColor]
    tooltip:AddLine(text, color[1], color[2], color[3])
end

-- Use a line post-call for placement near the existing item details/requirements.
-- Do not edit Blizzard's tooltip data; fall back to the end if no anchor is rendered.
local pending = setmetatable({}, { __mode = "k" })

local function OnItemPreCall(tooltip, data)
    pending[tooltip] = nil
    local text, pattern = GetRequirement(tooltip, data)
    if not text then return end
    local state = { data = data, text = text, pattern = pattern, firstLine = tooltip:NumLines() + 1 }
    if RequiresLevelXConfig.Placement == "details" then
        local priority = { [lineTypes.ItemName] = 1, [lineTypes.ItemLevel] = 2,
            [lineTypes.EquipSlot] = 3, [lineTypes.UsageRequirement] = 4 }
        local best = 0
        for _, line in ipairs(data.lines or {}) do
            if Readable(line) and Readable(line.type) then
                local rank = priority[line.type]
                if rank and rank >= best then
                    state.anchor = line
                    best = rank
                end
            end
        end
    end
    pending[tooltip] = state
end

local function OnLinePostCall(tooltip, line)
    local state = pending[tooltip]
    if state and state.anchor == line then
        AddRequirement(tooltip, state.text, state.pattern, state.firstLine)
        state.added = true
    end
end

local function OnItemPostCall(tooltip, data)
    local state = pending[tooltip]
    pending[tooltip] = nil
    if state and state.data == data and not state.added then
        AddRequirement(tooltip, state.text, state.pattern, state.firstLine)
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, _, loadedAddon)
    if loadedAddon ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    InitializeConfig()
    T.RegisterSettings()
end)

TooltipDataProcessor.AddTooltipPreCall(Enum.TooltipDataType.Item, OnItemPreCall)
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemPostCall)
for _, lineType in ipairs({ lineTypes.ItemName, lineTypes.ItemLevel, lineTypes.EquipSlot, lineTypes.UsageRequirement }) do
    TooltipDataProcessor.AddLinePostCall(lineType, OnLinePostCall)
end
