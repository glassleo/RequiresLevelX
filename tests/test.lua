-- Minimal WoW API mocks. Run from repository root with Lua 5.1+.
local tests, failures = 0, 0
local function equal(actual, expected)
    assert(actual == expected, ("expected %s, got %s"):format(tostring(expected), tostring(actual)))
end
local function test(name, fn)
    tests = tests + 1
    local ok, err = pcall(fn)
    if ok then print("PASS " .. name) else
        failures = failures + 1
        print("FAIL " .. name .. ": " .. tostring(err))
    end
end

local ns, event, pre, post, linePost = {}, nil, nil, nil, {}
local settings, controls = {}, {}
local playerLevel, lastQuery = 90, nil
local secret = {}
issecretvalue = function(value) return rawequal(value, secret) end
GetLocale = function() return "svSE" end
ITEM_MIN_LEVEL = "Requires Level %d"
UnitLevel = function() return playerLevel end
Enum = {
    TooltipDataType = { Item = 0 },
    TooltipDataLineType = { ItemName = 22, ItemLevel = 31, EquipSlot = 21, UsageRequirement = 43 },
    TooltipDataUsageRequirementType = { Level = 5 },
}
CreateFrame = function()
    return { RegisterEvent = function() end, UnregisterEvent = function() end,
        SetScript = function(self, _, fn) event = function(addon) fn(self, "ADDON_LOADED", addon) end end }
end
TooltipDataProcessor = {
    AddTooltipPreCall = function(_, fn) pre = fn end,
    AddTooltipPostCall = function(_, fn) post = fn end,
    AddLinePostCall = function(kind, fn) linePost[kind] = fn end,
}
C_Item = {
    GetItemLinkByGUID = function(guid) if guid == "guid" then return "item:guid" end end,
    GetItemInfo = function(identifier)
        lastQuery = identifier
        if identifier == "uncached" then return end
        local level = identifier == "low" and 1 or identifier == "variant" and 80 or 30
        if identifier == "secret" then level = secret end
        local equip = identifier == "consumable" and "" or "INVTYPE_HEAD"
        return "Item", identifier, 2, 100, level, "", "", 1, equip
    end,
}
Settings = {
    RegisterVerticalLayoutCategory = function() return {} end,
    RegisterAddOnCategory = function() end,
    RegisterAddOnSetting = function(_, variable, key, db, kind, _, default)
        equal(type(default), kind)
        local setting = { GetValue = function() return db[key] end,
            Reset = function() db[key] = default end }
        settings[key] = setting
        equal(variable, "RequiresLevelX_" .. key)
        return setting
    end,
    CreateCheckbox = function(_, setting)
        local control = { SetParentInitializer = function(self, parent, predicate)
            self.parent, self.predicate = parent, predicate
        end }
        controls[setting] = control
        return control
    end,
    CreateDropdown = function(_, setting, options)
        local control = Settings.CreateCheckbox(nil, setting)
        control.options = options()
        return control
    end,
    CreateControlTextContainer = function()
        local options = {}
        return { Add = function(_, value, label) options[#options + 1] = { value, label } end,
            GetData = function() return options end }
    end,
}
local function tooltip(name, anchored)
    local self = { name = name, lines = {}, colors = {} }
    function self:GetName() return self.name end
    function self:GetOwner() return anchored and { IsVisible = function() return true end } end
    function self:GetAnchorType() return anchored and "ANCHOR_CURSOR" or "ANCHOR_NONE" end
    function self:NumLines() return #self.lines end
    function self:GetPrimaryTooltipData() return self.data end
    function self:GetItem() return "name", self.link end
    function self:AddLine(text, r, g, b)
        self.lines[#self.lines + 1] = text
        self.colors[#self.lines] = { r, g, b }
        self["TextLeft" .. #self.lines] = { GetText = function() return text end }
    end
    return self
end
GameTooltip = tooltip("GameTooltip")
ItemRefTooltip = tooltip("ItemRefTooltip")
ShoppingTooltip1 = tooltip("ShoppingTooltip1")
local function data(fields)
    fields = fields or {}
    fields.lines = fields.lines or {
        { type = 22, leftText = "Item" },
        { type = 31, leftText = "Item Level 100" },
        { type = 21, leftText = "Head" },
        { type = 0, leftText = "Stats" },
    }
    return fields
end
local function render(tip, d, append, otherLine)
    if not append then tip.lines, tip.colors, tip.data = {}, {}, d end
    pre(tip, d)
    for _, line in ipairs(d.lines) do
        tip:AddLine(line.leftText)
        if linePost[line.type] then linePost[line.type](tip, line) end
    end
    if otherLine then tip:AddLine(otherLine) end
    post(tip, d)
    return tip.lines[#tip.lines]
end
local function reset()
    for _, setting in pairs(settings) do setting.Reset() end
    playerLevel = 90
    GameTooltip.link = nil
    lastQuery = nil
end
for _, filename in ipairs({ "Locale.lua", "Core.lua", "Config.lua" }) do
    assert(loadfile("!RequiresLevelX/" .. filename))("!RequiresLevelX", ns)
end

test("tooltip before saved variables does not error", function()
    equal(render(GameTooltip, data({ id = 1 })), "Stats")
end)
test("initialize only on own ADDON_LOADED; preserve false and fill missing defaults", function()
    RequiresLevelXConfig = { AddonEnabled = false, LevelColor = "invalid", unrelated = 42 }
    event("OtherAddon")
    equal(next(settings), nil)
    event("!RequiresLevelX")
    equal(RequiresLevelXConfig.AddonEnabled, false)
    equal(RequiresLevelXConfig.EquippableOnly, true)
    equal(RequiresLevelXConfig.LevelColor, "white")
    equal(RequiresLevelXConfig.unrelated, 42)
    equal(controls[settings.EquippableOnly].predicate(), false)
    reset()
    equal(controls[settings.EquippableOnly].predicate(), true)
    equal(RequiresLevelXConfig.AddonEnabled, true)
    equal(ns.defaults.AddonEnabled, true)
    equal(#controls[settings.LevelColor].options, 4)
end)
test("GUID and C_Item replacement (no global GetItemInfo)", function()
    reset()
    equal(render(GameTooltip, data({ guid = "guid" })), "Requires Level 30")
    equal(lastQuery, "item:guid")
end)
test("prefer hyperlink variant, then GUID, displayed link, ID", function()
    reset()
    equal(render(GameTooltip, data({ hyperlink = "variant", guid = "guid", id = 10 })), "Requires Level 80")
    equal(lastQuery, "variant")
    GameTooltip.link = "variant"
    equal(render(GameTooltip, data({ guid = "unknown", id = 10 })), "Requires Level 80")
    GameTooltip.link = nil
    equal(render(GameTooltip, data({ id = 10 })), "Requires Level 30")
    equal(lastQuery, 10)
end)
test("skip level one, unmet level, missing and secret data", function()
    reset()
    equal(render(GameTooltip, data({ hyperlink = "low" })), "Stats")
    playerLevel = 10
    equal(render(GameTooltip, data({ id = 1 })), "Stats")
    playerLevel = 90
    equal(render(GameTooltip, data({ hyperlink = "uncached" })), "Stats")
    equal(render(GameTooltip, data({ hyperlink = "secret" })), "Stats")
    equal(render(GameTooltip, data({ id = secret })), "Stats")
    equal(render(GameTooltip, data()), "Stats")
end)
test("disable addon and optionally include consumables", function()
    reset()
    equal(render(GameTooltip, data({ hyperlink = "consumable" })), "Stats")
    RequiresLevelXConfig.EquippableOnly = false
    equal(render(GameTooltip, data({ hyperlink = "consumable" })), "Requires Level 30")
    RequiresLevelXConfig.AddonEnabled = false
    equal(render(GameTooltip, data({ id = 1 })), "Stats")
end)
test("skip scanning and unanchored custom tooltips; accept visible custom and comparison", function()
    reset()
    equal(render(tooltip("HealBot_ScanTooltip", true), data({ id = 1 })), "Stats")
    equal(render(tooltip("Hidden", false), data({ id = 1 })), "Stats")
    equal(render(tooltip("Custom", true), data({ id = 1 })), "Requires Level 30")
    equal(render(ShoppingTooltip1, data({ id = 1 })), "Requires Level 30")
    equal(render(ItemRefTooltip, data({ id = 1 })), "Requires Level 30")
    RequiresLevelXConfig.ComparisonTooltips = false
    equal(render(ShoppingTooltip1, data({ id = 1 })), "Stats")
end)
test("duplicate detection from data and rendered colored lines", function()
    reset()
    local d = data({ id = 1 })
    d.lines[#d.lines + 1] = { type = 43, requirementType = 5, leftText = "Requires Level 30" }
    render(GameTooltip, d)
    equal(#GameTooltip.lines, 5)
    d = data({ id = 1 })
    d.lines[#d.lines + 1] = { type = 0, leftText = "|cffffffffRequires Level 35|r" }
    render(GameTooltip, d)
    equal(#GameTooltip.lines, 5)
    render(GameTooltip, data({ id = 1 }), false, "|cnWHITE_FONT_COLOR:Requires Level 30|r")
    equal(#GameTooltip.lines, 5)
end)
test("native requirement types and localized patterns", function()
    reset()
    ITEM_MIN_LEVEL = "Niveau %d requis."
    local d = data({ id = 1 })
    d.lines[#d.lines + 1] = { type = 0, leftText = "Niveau 30 requis." }
    render(GameTooltip, d)
    equal(#GameTooltip.lines, 5)
    ITEM_MIN_LEVEL = "Requires Level %d"
end)
test("near details placement and selected color", function()
    reset()
    RequiresLevelXConfig.Placement = "details"
    RequiresLevelXConfig.LevelColor = "gold"
    render(GameTooltip, data({ id = 1 }))
    equal(GameTooltip.lines[4], "Requires Level 30")
    equal(GameTooltip.lines[5], "Stats")
    equal(GameTooltip.colors[4][2], 0.82)
    local d = data({ id = 1, lines = { { type = 0, leftText = "Item" } } })
    equal(render(GameTooltip, d), "Requires Level 30")
end)
test("rebuild and append do not reuse stale primary links", function()
    reset()
    local d = data({ hyperlink = "variant" })
    render(GameTooltip, d)
    render(GameTooltip, d)
    equal(#GameTooltip.lines, 5)
    GameTooltip.link = "variant"
    equal(render(GameTooltip, data({ id = 1 }), true), "Requires Level 30")
    equal(#GameTooltip.lines, 10)
end)

print(("%d/%d tests passed"):format(tests - failures, tests))
if failures > 0 then os.exit(1) end
