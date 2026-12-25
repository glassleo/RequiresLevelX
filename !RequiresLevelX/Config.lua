local _, T = ...
local L = T.L

function T.RegisterSettings()
    local category = Settings.RegisterVerticalLayoutCategory("Requires Level X")

    local function Register(key, label)
        local default = T.defaults[key]
        return Settings.RegisterAddOnSetting(category, "RequiresLevelX_" .. key,
            key, RequiresLevelXConfig, type(default), L[label], default)
    end

    local enabled = Register("AddonEnabled", "Enable Addon")
    local parent = Settings.CreateCheckbox(category, enabled, L["Description"])

    local function EnableWithAddon(initializer)
        initializer:SetParentInitializer(parent, function() return enabled:GetValue() end)
    end

    local function Checkbox(key, label, description)
        EnableWithAddon(Settings.CreateCheckbox(category, Register(key, label), L[description]))
    end

    local function Dropdown(key, label, description, choices)
        local function GetOptions()
            local container = Settings.CreateControlTextContainer()
            for _, choice in ipairs(choices) do
                container:Add(choice[1], L[choice[2]])
            end
            return container:GetData()
        end
        EnableWithAddon(Settings.CreateDropdown(category, Register(key, label), GetOptions, L[description]))
    end

    Checkbox("EquippableOnly", "Equippable Items Only", "Equippable Description")
    Checkbox("ComparisonTooltips", "Equipment Comparison", "Comparison Description")
    Dropdown("LevelColor", "Required Level Color", "Color Description", {
        { "white", "White" }, { "gold", "Gold" }, { "green", "Green" }, { "blue", "Blue" },
    })
    Dropdown("Placement", "Tooltip Placement", "Placement Description", {
        { "bottom", "Bottom" }, { "details", "Near Item Details" },
    })

    -- The native Settings panel handles resetting every registered setting to its default.
    Settings.RegisterAddOnCategory(category)
end
