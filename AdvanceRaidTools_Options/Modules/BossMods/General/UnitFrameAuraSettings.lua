local E, L = unpack(ART)
local T = E.Templates
local BossMods = E:GetModule("BossMods")
local selectedDisplay = {}

local function build(parent, mod, isDisabled, requestLayout)
    local width = parent:GetWidth() or 0
    if width <= 0 then return {} end
    local tracker = T:MakeTracker()
    local track, y = tracker.track, 0
    local featureKey = mod.definition.featureKey
    local sections, ui = {}, {}
    local relayout
    local function full(widget)
        y = y + T:PlaceFull(parent, widget, y, width) + 6
    end
    local function refresh()
        mod:CallIfEnabled("Refresh")
        tracker.refresh()
    end
    local function disabled()
        return (type(isDisabled) == "function" and isDisabled() or isDisabled == true) or InCombatLockdown()
    end
    full(track(T:Header(parent, {text = L[mod.definition.labelKey or "BossMods_RaidFrameAuras"]})))
    -- one debuff at a time: pick it, then its settings are the rows below
    local values, sorting = {}, {}
    for _, display in ipairs(mod.definition.displays) do
        values[display.key] = display.label
        sorting[#sorting + 1] = display.key
    end
    if not values[selectedDisplay[featureKey]] then selectedDisplay[featureKey] = sorting[1] end
    full(track(T:Dropdown(parent, {
        label = L["Debuff"] or "Debuff",
        values = values,
        sorting = sorting,
        get = function() return selectedDisplay[featureKey] end,
        onChange = function(key)
            selectedDisplay[featureKey] = key
            if mod.previewKey and mod.previewKey ~= key then mod:SetPreview(nil) end
            relayout()
            tracker.refresh()
        end
    })))
    local topHeight = y
    for index, display in ipairs(mod.definition.displays) do
        local function settings() return mod:GetDisplaySettings(display) end
        local section = {rows = {}}
        sections[#sections + 1] = section
        section.key = display.key
        local function row(...)
            section.rows[#section.rows + 1] = {...}
        end
        local function checkbox(text, key)
            return track(T:Checkbox(parent, {
                text = text, get = function() return settings()[key] == true end,
                onChange = function(_, value) settings()[key] = value; refresh() end,
                disabled = disabled
            }))
        end
        row(checkbox(L["Enable"], "enabled"))
        row(checkbox(L["BossMods_RaidFrameAurasAllRoles"], "allRoles"))
        row(track(T:Checkbox(parent, {
            text = L["Preview"], get = function() return mod.previewKey == display.key end,
            onChange = function(_, value)
                mod:SetPreview(value and display.key or nil)
                tracker.refresh()
            end,
            disabled = disabled
        })))
        local function slider(label, key, minimum, maximum)
            return track(T:Slider(parent, {
                label = label, min = minimum, max = maximum, step = 1,
                value = settings()[key], get = function() return settings()[key] end,
                onChange = function(value) settings()[key] = value; refresh() end,
                disabled = disabled
            }))
        end
        row(slider(L["Size"], "size", 16, 64))
        local limit = display.unit and 600 or 100
        local x = slider(L["OffsetX"], "x", -limit, limit)
        local offsetY = slider(L["OffsetY"], "y", -limit, limit)
        row(x, offsetY)
        row(checkbox(L["BossMods_RaidFrameAurasCooldown"], "showCooldown"))
        row(checkbox(L["BossMods_RaidFrameAurasCountdown"], "showCountdown"))
    end
    relayout = function()
        y = topHeight
        for _, section in ipairs(sections) do
            local shown = section.key == selectedDisplay[featureKey]
            for _, widgets in ipairs(section.rows) do
                for _, widget in ipairs(widgets) do widget.frame:SetShown(shown) end
                if shown then
                    if #widgets == 1 then full(widgets[1])
                    else y = y + T:PlaceRow(parent, widgets, y, width) + 6 end
                end
            end
        end
        ui.height = y + 10
        parent:SetHeight(ui.height)
        if requestLayout then requestLayout() end
    end
    ui.Refresh = tracker.refresh
    ui.Release = function() mod:SetPreview(nil); tracker.release() end
    relayout()
    return ui
end

for _, featureKey in ipairs(BossMods.unitFrameAuraFeatures) do
    BossMods:RegisterBossSettingsBuilder(featureKey, build)
end
