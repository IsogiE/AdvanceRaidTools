local E, L = unpack(ART)

E:RegisterModuleDefaults("BossMods", {
    enabled = true,
    activeTab = "Misc",
    featureEnabled = {PullTools = true}
})

local BossMods = E:NewModule("BossMods", "AceEvent-3.0")

local features = E:CreateFeatureRegistry()
local raidTabs = E:CreateFeatureRegistry()
BossMods.features = features
BossMods.raidTabs = raidTabs

-- Sort features by their tab's order first, then their own order
features:SetSortKey(function(fa, fb)
    if fa.tab ~= fb.tab then
        local ta, tb = raidTabs:Get(fa.tab), raidTabs:Get(fb.tab)
        local ao = ta and ta.order or 1000
        local bo = tb and tb.order or 1000

        if ao ~= bo then
            return ao < bo
        end

        return (fa.tab or "") < (fb.tab or "")
    end

    local ag = fa.groupOrder or fa.bossOrder
    local bg = fb.groupOrder or fb.bossOrder
    if ag or bg then
        ag = ag or fa.order or 100
        bg = bg or fb.order or 100
        if ag ~= bg then
            return ag < bg
        end
    end

    if fa.order == fb.order then
        return fa.key < fb.key
    end

    return fa.order < fb.order
end)

-- Per-feature settings builder registry
-- [key] = function(parent, mod, isDisabled, requestLayout) -> settingsHandle
BossMods.settingsBuilders = {}

function BossMods:RegisterRaidTab(key, opts)
    opts = opts or {}

    raidTabs:Register(key, {
        labelKey = opts.labelKey or key,
        order = opts.order or 1000,
        hideFromInterface = opts.hideFromInterface,
        showFromInterface = opts.showFromInterface,
        game = opts.game,
        settingsKey = opts.settingsKey
    })

    features:Resort()
    E:SendMessage("ART_BOSSMODS_TABS_CHANGED")
end

function BossMods:RegisterFeature(key, opts)
    assert(type(opts) == "table", "RegisterFeature: opts required")
    assert(
        type(opts.moduleName) == "string" and opts.moduleName ~= "",
        "RegisterFeature: opts.moduleName required"
    )

    local tab = opts.tab or "Misc"

    -- Auto-register unknown tabs so a new boss file doesn't drop
    if not raidTabs:Has(tab) then
        self:Warn(
            "feature '%s' references unknown tab '%s'; auto-registering",
            key,
            tab
        )

        self:RegisterRaidTab(tab, {
            labelKey = tab,
            order = 1000
        })
    end

    features:Register(key, {
        order = opts.order or 100,
        tab = tab,
        navLabelKey = opts.navLabelKey,
        navLabel = opts.navLabel,
        groupKey = opts.groupKey or opts.bossKey,
        groupLabelKey = opts.groupLabelKey or opts.bossLabelKey,
        groupLabel = opts.groupLabel or opts.bossName,
        groupOrder = opts.groupOrder or opts.bossOrder,
        bossKey = opts.bossKey,
        bossLabelKey = opts.bossLabelKey,
        bossName = opts.bossName,
        bossOrder = opts.bossOrder,
        labelKey = opts.labelKey or key,
        descKey = opts.descKey,
        moduleName = opts.moduleName
    })

    E:SetModuleParent(opts.moduleName, self.moduleName)
    E:SendMessage("ART_BOSSMODS_FEATURES_CHANGED")
end

function BossMods:RegisterBossSettingsBuilder(key, fn)
    assert(
        type(key) == "string" and key ~= "",
        "RegisterBossSettingsBuilder: key required"
    )
    assert(
        type(fn) == "function",
        "RegisterBossSettingsBuilder: fn required"
    )

    self.settingsBuilders[key] = fn

    if E.OptionsUI and E.OptionsUI.mainFrame and E.RebuildOptions then
        E:RebuildOptions()
    end
end

function BossMods:GetSettingsBuilder(key)
    return self.settingsBuilders[key]
end

function BossMods:GetTabs()
    local _, _, _, interfaceVersion = GetBuildInfo()
    interfaceVersion = tonumber(interfaceVersion)
    local game = E:IsForeverClient() and "forever" or "retail"
    return raidTabs:Filter(function(tab)
        if tab.game and tab.game ~= game then
            return false
        end
        if tab.showFromInterface and interfaceVersion and interfaceVersion < tab.showFromInterface then
            return false
        end
        return not tab.hideFromInterface or not interfaceVersion
            or interfaceVersion < tab.hideFromInterface
    end)
end

function BossMods:GetFeaturesForTab(tab)
    return features:Filter(function(f)
        return f.tab == tab
    end)
end

function BossMods:GetFeature(key)
    return features:Get(key)
end


function BossMods:IsFeatureEnabled(key)
    self.db.featureEnabled = self.db.featureEnabled or {}
    return self.db.featureEnabled[key] ~= false
end

function BossMods:SetFeatureEnabled(key, enabled)
    self.db.featureEnabled = self.db.featureEnabled or {}
    self.db.featureEnabled[key] = enabled and true or false
    E:SendMessage("ART_BOSSMODS_FEATURE_ENABLED_CHANGED", key, enabled and true or false)
end

function BossMods:GetFeatureModule(key)
    local feature = features:Get(key)

    if not feature then
        return nil
    end

    return E:GetModule(feature.moduleName, true)
end

E:MountMethods(E, {
    GetBossMods = function()
        return BossMods
    end
}, {
    noClobber = true
})

-- New raids can append here or call BossMods:RegisterRaidTab
BossMods:RegisterRaidTab("Misc", {
    labelKey = "BossMods_Misc",
    order = 10
})

BossMods:RegisterRaidTab("General", {
    labelKey = "BossMods_General",
    order = 5
})

BossMods:RegisterRaidTab("RaidAnchors", {
    labelKey = "BossMods_RaidAnchors",
    order = 15,
    settingsKey = "DisplayTemplates"
})

BossMods:RegisterRaidTab("Queldanas", {
    labelKey = "BossMods_Queldanas",
    order = 20,
    hideFromInterface = 120100,
    game = "retail"
})

BossMods:RegisterRaidTab("Voidspire", {
    labelKey = "BossMods_Season1",
    order = 30,
    hideFromInterface = 120100,
    game = "retail"
})

BossMods:RegisterRaidTab("Dreamrift", {
    labelKey = "BossMods_Dreamrift",
    order = 40,
    hideFromInterface = 120200,
    game = "retail"
})

BossMods:RegisterRaidTab("VenomousAbyss", {
    labelKey = "BossMods_VenomousAbyss",
    order = 50,
    hideFromInterface = 120200,
    game = "retail"
})

BossMods:RegisterRaidTab("UnbindingOfKithix", {
    labelKey = "BossMods_Kithix",
    order = 60,
    hideFromInterface = 120200,
    game = "retail"
})

BossMods:RegisterRaidTab("Worldcore", {
    labelKey = "BossMods_Worldcore",
    order = 70,
    showFromInterface = 120200,
    game = "retail"
})

BossMods:RegisterRaidTab("Gearhold", {
    labelKey = "BossMods_Gearhold",
    order = 80,
    showFromInterface = 120200,
    game = "retail"
})

E:FlushModuleFeatureRegistrations("BossMods")
