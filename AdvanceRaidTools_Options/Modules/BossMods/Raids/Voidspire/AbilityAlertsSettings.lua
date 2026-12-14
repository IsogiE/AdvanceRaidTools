local E = unpack(ART)
local CreateFrame, C_Timer, hooksecurefunc = E:DiagnosticBindings("AdvanceRaidTools_Options/Modules/BossMods/Raids/Voidspire/AbilityAlertsSettings")
local T = E.Templates

local BossMods = E:GetModule("BossMods", true)

if not BossMods then
    return
end

local MODULE_NAME = "BossMods_VoidspireAbilityAlerts"

local BOSS_FEATURES = {
    { featureKey = "VoidspireImperator", bossKey = "Imperator" },
    { featureKey = "VoidspireVorasius", bossKey = "Vorasius" },
    { featureKey = "VoidspireSalhadaar", bossKey = "Salhadaar" },
    { featureKey = "VoidspireVaelgorEzzorak", bossKey = "VaelgorEzzorak" },
    { featureKey = "VoidspireVanguard", bossKey = "Vanguard" },
    { featureKey = "VoidspireAlleria", bossKey = "Alleria" },
    { featureKey = "DreamriftChimaerus", bossKey = "Chimaerus" },
    { featureKey = "QueldanasBeloren", bossKey = "Beloren" },
    { featureKey = "QueldanasLura", bossKey = "Lura" },
    { featureKey = "SporefallRotmire", bossKey = "Rotmire" },
    { featureKey = "UnbindingOfKithixKithix", bossKey = "Kithix", moduleName = "BossMods_KithixAbilityAlerts" }
}

local ROW_GAP = 6
local HEADER_GAP = 10
local OUTLINE_VALUES = {
    [""] = "None",
    OUTLINE = "Outline",
    THICKOUTLINE = "Thick Outline",
    OUTLINE_SLUG = "Slug Outline"
}

local OUTLINE_SORTING = {
    "",
    "OUTLINE",
    "THICKOUTLINE",
    "OUTLINE_SLUG"
}

local function fontValues()
    return E:MediaList("font")
end

local function statusBarValues()
    return E:MediaList("statusbar")
end

local AUDIO_MODE_VALUES = {
    tts = "Text to Speech",
    sound = "Sound file"
}

local AUDIO_MODE_SORTING = {
    "tts",
    "sound"
}

local SOUND_CHANNEL_VALUES = {
    Master = "Master",
    SFX = "Sound Effects",
    Music = "Music",
    Ambience = "Ambience",
    Dialog = "Dialog"
}

local SOUND_CHANNEL_SORTING = {
    "Master",
    "SFX",
    "Music",
    "Ambience",
    "Dialog"
}

-------------------------------------------------------------------------------
-- Data
-------------------------------------------------------------------------------

-- the ability row that is open on each boss page (this session only)
local openAbility = {}

local function getBossData(bossKey)
    for _, source in ipairs({
        E.VoidspireAbilityData,
        E.DreamriftAbilityData,
        E.QueldanasAbilityData,
        E.SporefallAbilityData,
        E.UnbindingOfKithixAbilityData
    }) do
        for _, boss in ipairs(source or {}) do
            if boss.bossKey == bossKey then
                return boss
            end
        end
    end
end

local function ensureAppearanceOverrideMigration(mod)
    if mod.db.appearanceOverrideMigration == 1 then
        return
    end

    mod.db.abilities = mod.db.abilities or {}

    for _, settings in pairs(mod.db.abilities) do
        if type(settings) == "table" then
            settings.bar = settings.bar or {}
            settings.text = settings.text or {}
            settings.bar.overrideAppearance = false
            settings.text.overrideAppearance = false
        end
    end

    mod.db.appearanceOverrideMigration = 1
end

local function ensureAbilitySettings(mod, spellID)
    mod.db.abilities = mod.db.abilities or {}

    local settings = mod:GetAbilitySettings(spellID)

    if not settings then
        local storageKey = mod:GetAbilityStorageKey(spellID)

        if not storageKey then
            return nil
        end

        settings = {}
        mod.db.abilities[storageKey] = settings
    end

    -- The individual bar, text and audio toggles are the alert switches.
    -- Keep legacy profiles from retaining the removed ability-wide gate.
    settings.enabled = true

    if settings.removeCastTimeAdjustment == nil then
        settings.removeCastTimeAdjustment = false
    end

    settings.difficulties = type(settings.difficulties) == "table"
        and settings.difficulties
        or {}

    if settings.difficulties.normal == nil then
        settings.difficulties.normal = true
    end

    if settings.difficulties.heroic == nil then
        settings.difficulties.heroic = true
    end

    if settings.difficulties.mythic == nil then
        settings.difficulties.mythic = true
    end

    settings.bar = settings.bar or {}

    if settings.bar.overrideAppearance == nil then
        settings.bar.overrideAppearance = false
    end

    if settings.bar.overrideAppearance
        and settings.bar.overrideAppearanceInitialized == nil
    then
        settings.bar.overrideAppearanceInitialized = true
    end

    if settings.bar.enabled == nil then
        local ability = mod.GetAbility and mod:GetAbility(spellID)
        settings.bar.enabled = ability and ability.kind ~= nil or false
    end

    if settings.bar.unattached == nil then
        settings.bar.unattached = false
    end

    settings.bar.secondsBefore =
        tonumber(settings.bar.secondsBefore) or 5

    settings.bar.delayBy =
        tonumber(settings.bar.delayBy) or 0

    if settings.bar.text == nil or settings.bar.text == "{spell}" then
        settings.bar.text = ""
    end
settings.bar.width =
    tonumber(settings.bar.width) or 300

settings.bar.height =
    tonumber(settings.bar.height) or 24

if settings.bar.iconEnabled == nil then
    settings.bar.iconEnabled = true
end

settings.bar.iconSize =
    tonumber(settings.bar.iconSize) or 24

settings.bar.texture =
    settings.bar.texture or "Clean"

settings.bar.fillColor =
    settings.bar.fillColor
    or {
        0.20,
        0.60,
        1.00,
        1.00
    }

if settings.bar.individualFillColorInitialized ~= true then
    local ability = mod.GetAbility and mod:GetAbility(spellID)
    local defaults = mod.GetBossDefaults
        and mod:GetBossDefaults(ability and ability.bossKey or "Unknown")
    local defaultColor = defaults
        and defaults.bar
        and defaults.bar.fillColor

    if settings.bar.overrideAppearance ~= true and defaultColor then
        settings.bar.fillColor = {
            defaultColor[1] or defaultColor.r or 0.20,
            defaultColor[2] or defaultColor.g or 0.60,
            defaultColor[3] or defaultColor.b or 1.00,
            defaultColor[4] or defaultColor.a or 1.00
        }
    end

    settings.bar.individualFillColorInitialized = true
end

settings.bar.backgroundColor =
    settings.bar.backgroundColor
    or {
        0.00,
        0.00,
        0.00,
        1.00
    }

settings.bar.backgroundOpacity =
    tonumber(settings.bar.backgroundOpacity) or 0.30
settings.bar.font =
    settings.bar.font or {}

settings.bar.font.name =
    settings.bar.font.name or "Friz Quadrata TT"

settings.bar.font.size =
    tonumber(settings.bar.font.size) or 14

settings.bar.font.outline =
    settings.bar.font.outline or "OUTLINE"

    settings.text = settings.text or {}

    if settings.text.overrideAppearance == nil then
        settings.text.overrideAppearance = false
    end

    if settings.text.overrideAppearance
        and settings.text.overrideAppearanceInitialized == nil
    then
        settings.text.overrideAppearanceInitialized = true
    end

    if settings.text.enabled == nil then
        settings.text.enabled = false
    end

    if settings.text.unattached == nil then
        settings.text.unattached = false
    end

    settings.text.secondsBefore =
        tonumber(settings.text.secondsBefore) or 7

    settings.text.delayBy =
        tonumber(settings.text.delayBy) or 0

    settings.text.message =
        settings.text.message or "{spell} in {time}"
settings.text.font =
    settings.text.font or {}

settings.text.font.name =
    settings.text.font.name or "Friz Quadrata TT"

settings.text.font.size =
    tonumber(settings.text.font.size) or 34

settings.text.font.outline =
    settings.text.font.outline or "THICKOUTLINE"

    settings.text.countdown = true

    if settings.text.showOneDecimal == nil then
        settings.text.showOneDecimal = true
    end

    settings.audio = settings.audio or {}

    if settings.audio.enabled == nil then
        settings.audio.enabled = false
    end

    settings.audio.secondsBefore =
        tonumber(settings.audio.secondsBefore) or 3

    settings.audio.delayBy =
        tonumber(settings.audio.delayBy) or 0

    settings.audio.mode =
        settings.audio.mode or "tts"

    settings.audio.sound =
        settings.audio.sound or "None"

    settings.audio.channel =
        settings.audio.channel or "Master"

    settings.audio.ttsText =
        settings.audio.ttsText or "{spell} in {time}"

    settings.audio.voiceID =
        tonumber(settings.audio.voiceID) or 0

    if settings.audio.countdown == nil then
        settings.audio.countdown = false
    end

    return settings
end

local function copyColor(value, fallback)
    value = value or fallback or {}

    return {
        value[1] or value.r or 1,
        value[2] or value.g or 1,
        value[3] or value.b or 1,
        value[4] or value.a or 1
    }
end

local function copyDefaultBarAppearance(mod, bossKey, settings)
    local appearance = mod:GetBossDefaults(bossKey) or {}
    local defaults = appearance.bar or {}
    local font = defaults.font or {}

    settings.width = tonumber(defaults.width) or settings.width
    settings.height = tonumber(defaults.height) or settings.height
    settings.iconEnabled = defaults.iconEnabled ~= false
    settings.iconSize = tonumber(defaults.iconSize) or settings.iconSize or 24
    settings.texture = defaults.texture or settings.texture or "Clean"
    settings.backgroundColor =
        copyColor(defaults.backgroundColor, settings.backgroundColor)
    settings.backgroundOpacity =
        tonumber(defaults.backgroundOpacity) or settings.backgroundOpacity
    settings.font = settings.font or {}
    settings.font.name = font.name or settings.font.name
    settings.font.size = tonumber(font.size) or settings.font.size
    settings.font.outline = font.outline or settings.font.outline
end

local function copyDefaultTextAppearance(mod, bossKey, settings)
    local appearance = mod:GetBossDefaults(bossKey) or {}
    local defaults = appearance.text or {}
    local font = defaults.font or {}

    settings.font = settings.font or {}
    settings.font.name = font.name or settings.font.name
    settings.font.size = tonumber(font.size) or settings.font.size
    settings.font.outline = font.outline or settings.font.outline
end

local function ensureBossDefaults(mod, bossKey)
    return mod:GetBossDefaults(bossKey)
end

-------------------------------------------------------------------------------
-- Ability Alerts UI
-------------------------------------------------------------------------------

local function buildAbilityAlertsBody(
    rightPanel,
    abilityMod,
    isDisabled,
    startY,
    rebuildCurrentPage,
    bossKey
)
    local widthPx = rightPanel:GetWidth() or 0

    if widthPx <= 0 then
        return {
            height = startY or 1
        }
    end

    local bossData = getBossData(bossKey)

    ensureAppearanceOverrideMigration(abilityMod)

    if not bossData then
        return {
            height = startY or 1
        }
    end

    local tracker = T:MakeTracker()
    local track = tracker.track
    local positionChangedCallback = function()
        tracker.refresh()
    end

    abilityMod.positionChangedCallback = positionChangedCallback

    local function refreshLive()
        if abilityMod.CallIfEnabled then
            abilityMod:CallIfEnabled("Refresh")
        end

        tracker.refresh()
    end

local function checkbox(opts)
    local control = track(T:Checkbox(rightPanel, {
        text = opts.text,
        labelTop = opts.labelTop,

        checked =
            type(opts.get) == "function"
            and opts.get()
            or false,

        get = opts.get,

        onChange = function(_, value)
            opts.onChange(value)
            refreshLive()
        end,

        disabled = opts.disabled or isDisabled
    }))

    if control.Refresh then
        control.Refresh()
    end

    return control
end

local function rebuildCheckbox(opts)
    local control = track(T:Checkbox(rightPanel, {
        text = opts.text,
        labelTop = opts.labelTop,
        checked = type(opts.get) == "function" and opts.get() or false,
        get = opts.get,
        onChange = function(_, value)
            opts.onChange(value)
            refreshLive()

            if rebuildCurrentPage then
                C_Timer.After(0, rebuildCurrentPage)
            end
        end,
        disabled = opts.disabled or isDisabled
    }))

    if control.Refresh then
        control.Refresh()
    end

    return control
end

local function color(opts)
    local current = opts.get()

    return track(T:ColorSwatch(rightPanel, {
        label = opts.label,
        labelTop = true,
        hasAlpha = opts.hasAlpha ~= false,

        r = current[1] or current.r or 1,
        g = current[2] or current.g or 1,
        b = current[3] or current.b or 1,
        a = current[4] or current.a or 1,

        onChange = function(r, g, b, a)
            opts.onChange(r, g, b, a)
            refreshLive()
        end,

        disabled = opts.disabled or isDisabled
    }))
end

    local function slider(opts)
        return track(T:Slider(rightPanel, {
            label = opts.label,
            min = opts.min,
            max = opts.max,
            step = opts.step or 1,

            value = opts.get(),
            get = opts.get,

            onChange = function(value)
                opts.onChange(value)
                refreshLive()
            end,

            disabled = opts.disabled or isDisabled
        }))
    end

    local function editBox(opts)
        return track(T:EditBox(rightPanel, {
            label = opts.label,
            get = opts.get,

            onCommit = function(value)
                opts.onChange(value)
                refreshLive()
                return value
            end,

            commitOn = "enter",
            highlight = true,

            disabled = opts.disabled or isDisabled
        }))
    end

local function dropdown(opts)
    return track(T:Dropdown(rightPanel, {
        label = opts.label,
        values = opts.values,
        sorting = opts.sorting,

        get = opts.get,

        onChange = function(value)
            opts.onChange(value)
            if opts.playSample then
                opts.playSample(value)
            end
            refreshLive()
        end,

        disabled = opts.disabled or isDisabled
    }))
end


    local function button(opts)
        return track(T:Button(rightPanel, {
            text = opts.text,
            tooltip = opts.tooltip,
            onClick = opts.onClick,
            disabled = opts.disabled or isDisabled
        }))
    end

    local function row(y, widgets)
        return y
            + T:PlaceRow(
                rightPanel,
                widgets,
                y,
                widthPx
            )
            + ROW_GAP
    end

    local function full(y, widget)
        return y
            + T:PlaceFull(
                rightPanel,
                widget,
                y,
                widthPx
            )
            + ROW_GAP
    end

    local function section(y, text)
        local header = track(T:Header(rightPanel, {
            text = text
        }))

        return y
            + T:PlaceFull(
                rightPanel,
                header,
                y,
                widthPx
            )
            + HEADER_GAP
    end

    local y = startY or 0
    local positionHandles = {}
    local unlockCtrl

    y = full(y, track(T:Header(rightPanel, {
        text = "Ability Alerts"
    })))

    local abilityValues = {}
    local abilitySorting = {}

    for _, ability in ipairs(bossData.abilities or {}) do
        local spellID = tonumber(ability.spellID)

        if spellID then
            abilityValues[spellID] =
                ability.name or tostring(spellID)

            abilitySorting[#abilitySorting + 1] = spellID
        end
    end

    table.sort(abilitySorting, function(a, b)
        local abilityA
        local abilityB

        for _, ability in ipairs(bossData.abilities or {}) do
            if tonumber(ability.spellID) == a then
                abilityA = ability
            elseif tonumber(ability.spellID) == b then
                abilityB = ability
            end
        end

        local orderA = abilityA and abilityA.order or 100
        local orderB = abilityB and abilityB.order or 100

        if orderA ~= orderB then
            return orderA < orderB
        end

        return a < b
    end)

    local firstAbility = bossData.abilities
        and bossData.abilities[1]

    -- the row that is open in the overview (not saved: the page opens on
    -- the overview every time)
    local selectedSpellID = openAbility[bossKey]

    if selectedSpellID and not abilityValues[selectedSpellID] then
        selectedSpellID = nil
        openAbility[bossKey] = nil
    end


    y = full(y, T:PreviewToggle(rightPanel, {
        module = abilityMod,
        bossKey = bossKey,
        tracker = tracker,
        disabled = isDisabled
    }))

    ---------------------------------------------------------------------------
    -- Abilities
    ---------------------------------------------------------------------------

    local selectedAbility

    for _, ability in ipairs(bossData.abilities or {}) do
        if tonumber(ability.spellID) == selectedSpellID then
            selectedAbility = ability
            break
        end
    end

    -- every ability of the boss at once: what it shows and in which colour.
    -- Clicking a row opens that ability's own settings right under it.
    local overviewRows = {}
    local overviewCells = {}
    local function inOverview(columnKey)
        local cells = overviewCells[selectedSpellID]
        return cells and cells[columnKey] ~= nil
    end

    for _, rowSpellID in ipairs(abilitySorting) do
        local ability

        for _, candidate in ipairs(bossData.abilities or {}) do
            if tonumber(candidate.spellID) == rowSpellID then
                ability = candidate
                break
            end
        end

        local settings = ability
            and ensureAbilitySettings(abilityMod, ability.spellID)

        if settings then
            local function pending() return false end
            local function firstView() end
            local hasBar, hasText, hasAudio = true, true, true
            local cells = {}

            if hasBar then
                cells.bar = {
                    get = function() return settings.bar.enabled and true or false end,
                    set = function(value) settings.bar.enabled = value and true or false end
                }
                cells.color = {
                    get = function()
                        local c = settings.bar.fillColor or {}
                        return c[1] or c.r or 1, c[2] or c.g or 0, c[3] or c.b or 0, c[4] or c.a or 1
                    end,
                    set = function(r, g, b, a) settings.bar.fillColor = {r, g, b, a} end
                }
            end

            if hasText then
                cells.text = {
                    get = function()
                        if pending() then return false end
                        return settings.text.enabled and true or false
                    end,
                    set = function(value)
                        firstView()
                        settings.text.enabled = value and true or false
                    end
                }
            end

            if hasAudio then
                cells.audio = {
                    get = function()
                        if pending() then return false end
                        return settings.audio.enabled and true or false
                    end,
                    set = function(value)
                        firstView()
                        settings.audio.enabled = value and true or false
                    end
                }
            end

            overviewCells[rowSpellID] = cells
            overviewRows[#overviewRows + 1] = {
                key = rowSpellID,
                name = abilityValues[rowSpellID],
                cells = cells
            }
        end
    end

    local overview = track(T:SettingsTable(rightPanel, {
        nameTitle = "Ability",
        columns = {
            {key = "bar", title = "Bar", kind = "check", bulk = true},
            {key = "text", title = "Text", kind = "check", bulk = true},
            {key = "audio", title = "Sound", kind = "check", bulk = true},
            {key = "color", title = "Color", kind = "color"}
        },
        rows = overviewRows,
        expanded = function() return openAbility[bossKey] end,
        onRowClick = function(key)
            openAbility[bossKey] = openAbility[bossKey] ~= key and key or nil

            if rebuildCurrentPage then
                C_Timer.After(0, rebuildCurrentPage)
            end
        end,
        disabled = isDisabled,
        onChanged = function(rowKey, columnKey)
            refreshLive()

            -- the open row's own settings follow its switches
            if columnKey ~= "color"
                and openAbility[bossKey]
                and (rowKey == nil or rowKey == openAbility[bossKey])
                and rebuildCurrentPage
            then
                C_Timer.After(0, rebuildCurrentPage)
            end
        end
    }))

    local overviewY = y
    y = full(y, overview)

    -- the open row's settings are built inside the table, under the row
    local pagePanel, pageWidth = rightPanel, widthPx

    if selectedAbility then
        overview.frame:SetWidth(math.min(widthPx, 640))
        overview._relayout()
        rightPanel = overview.detailHost
        widthPx = math.max(1, rightPanel:GetWidth() or 1)
        y = 0
        local ability = selectedAbility
        local spellID = ability.spellID
        local settings =
            ensureAbilitySettings(abilityMod, spellID)


        y = section(y, "Active difficulties")

        y = row(y, {
            checkbox({
                text = "Normal",
                labelTop = true,
                get = function() return settings.difficulties.normal end,
                onChange = function(value)
                    settings.difficulties.normal = value
                end
            }),
            checkbox({
                text = "Heroic",
                labelTop = true,
                get = function() return settings.difficulties.heroic end,
                onChange = function(value)
                    settings.difficulties.heroic = value
                end
            }),
            checkbox({
                text = "Mythic",
                labelTop = true,
                get = function() return settings.difficulties.mythic end,
                onChange = function(value)
                    settings.difficulties.mythic = value
                end
            })
        })

        local hasDisplayFrame =
            (
                (
                    settings.bar
                    and settings.bar.enabled
                )
                or
                (
                    settings.text
                    and settings.text.enabled
                )
            )

        if hasDisplayFrame then
            local unlockY

            -- the bar follows the Bars anchor and the text the Raid text
            -- anchor unless they were moved or put on another anchor
            local anchors = {}
            for _, kind in ipairs({"bar", "text"}) do
                if settings[kind] and settings[kind].enabled then
                    local part = settings[kind]
                    local function apply()
                        abilityMod.displayPositionsDirty = true
                        if abilityMod.ApplyPositions then abilityMod:ApplyPositions(true) end
                    end
                    anchors[#anchors + 1] = {
                        kind = kind,
                        adapter = {
                            get = function()
                                if part.unattached then return T.ANCHOR_OWN end
                                return part.anchor or kind
                            end,
                            set = function(key)
                                part.anchor = key ~= kind and key or nil
                                part.unattached = false
                                apply()
                            end,
                            own = function()
                                local collection = kind == "bar" and abilityMod.bars or abilityMod.textAlerts
                                local object = collection and collection[spellID]
                                local frame = object and object.frame
                                if frame and frame.GetCenter and frame:GetCenter() then
                                    local save = kind == "bar" and abilityMod.SaveBarPosition or abilityMod.SaveTextPosition
                                    save(abilityMod, spellID, E:GetFramePosition(frame))
                                else
                                    part.unattached = true
                                    apply()
                                end
                            end,
                            reset = function()
                                part.unattached = false
                                apply()
                            end
                        }
                    }
                end
            end

            unlockY, unlockCtrl =
                T:UnlockController(
                    rightPanel,
                    y,
                    widthPx,
                    {
                        tracker = tracker,
                        isDisabled = isDisabled,
                        anchors = anchors,
                        onAnchorChanged = function() tracker.refresh() end,
                        onEditModeChanged = function(value)
                            abilityMod:SetEditMode(value, bossKey)
                        end
                    }
                )

            y = unlockY
        end

        local testAlert = button({
            text = "Test alert",

            tooltip = "Tests the currently enabled bar, text and audio settings.",

            onClick = function()
                abilityMod:TestAbility(spellID)
            end,

            disabled = function()
                return isDisabled()
            end
        })

        y = full(y, testAlert)

        if tonumber(ability.castTimeAdjustment)
            and tonumber(ability.castTimeAdjustment) > 0
        then
            y = section(y, "Timing")

            local removeCastAdjustment = checkbox({
                text = "Remove Cast Time Adjustments",
                labelTop = true,
                get = function()
                    return settings.removeCastTimeAdjustment == true
                end,
                onChange = function(value)
                    settings.removeCastTimeAdjustment = value
                end,
                disabled = function()
                    return isDisabled()
                end
            })

            y = full(y, removeCastAdjustment)

        end

        -----------------------------------------------------------------------
        -- Bar
        -----------------------------------------------------------------------

        y = section(y, "Bar")

        local enableBar = rebuildCheckbox({
            text = "Enable bar",
            labelTop = true,
            get = function() return settings.bar.enabled end,
            onChange = function(value) settings.bar.enabled = value end,
            disabled = function()
                return isDisabled() or not settings.enabled
            end
        })

        -- the row's own tick in the overview is this switch
        if inOverview("bar") then
            enableBar.frame:Hide()
        else
            y = full(y, enableBar)
        end

        if settings.bar.enabled then
            local barFillColor = color({
                label = "Bar color",
                get = function() return settings.bar.fillColor end,
                onChange = function(r, g, b, a)
                    settings.bar.fillColor = {r, g, b, a}

                    if abilityMod.Refresh then
                        abilityMod:Refresh()
                    end
                end,
                disabled = function()
                    return isDisabled() or not settings.enabled
                end
            })

            if inOverview("color") then
                barFillColor.frame:Hide()
            else
                y = full(y, barFillColor)
            end

            if settings.bar.unattached then
                y = T:XYOffsetControls(rightPanel, y, widthPx, {
                    tracker = tracker,
                    getPosition = function()
                        return abilityMod:GetBarPosition(spellID)
                    end,
                    setPosition = function(position)
                        abilityMod:SaveBarPosition(spellID, position)
                    end,
                    disabled = function()
                        return isDisabled() or not settings.enabled
                    end,
                    xInputLabel = "Bar X value",
                    yInputLabel = "Bar Y value"
                })
            end

            local barSeconds = slider({
                label = "Seconds before", min = 1, max = 30,
                get = function() return settings.bar.secondsBefore end,
                onChange = function(value) settings.bar.secondsBefore = math.floor(value) end,
                disabled = function() return isDisabled() or not settings.enabled end
            })

            local barDelay = slider({
                label = "Delay by", min = 0, max = 30,
                get = function() return settings.bar.delayBy end,
                onChange = function(value) settings.bar.delayBy = math.floor(value) end,
                disabled = function() return isDisabled() or not settings.enabled end
            })

            y = row(y, { barSeconds, barDelay })

            local barText = editBox({
                label = "Custom bar name (blank uses ability name)",
                get = function() return settings.bar.text end,
                onChange = function(value) settings.bar.text = value end,
                disabled = function() return isDisabled() or not settings.enabled end
            })

            y = full(y, barText)

            local overrideBarAppearance = rebuildCheckbox({
                text = "Override default bar appearance",
                labelTop = true,
                get = function() return settings.bar.overrideAppearance end,
                onChange = function(value)
                    if value
                        and not settings.bar.overrideAppearanceInitialized
                    then
                        copyDefaultBarAppearance(
                            abilityMod,
                            bossKey,
                            settings.bar
                        )
                        settings.bar.overrideAppearanceInitialized = true
                    end

                    settings.bar.overrideAppearance = value
                end,
                disabled = function() return isDisabled() or not settings.enabled end
            })

            y = full(y, overrideBarAppearance)

            if settings.bar.overrideAppearance then
                local barWidth = slider({
                    label = "Bar width", min = 100, max = 800, step = 5,
                    get = function() return settings.bar.width end,
                    onChange = function(value) settings.bar.width = math.floor(value) end,
                    disabled = function() return isDisabled() or not settings.enabled end
                })

                local barHeight = slider({
                    label = "Bar height", min = 10, max = 80,
                    get = function() return settings.bar.height end,
                    onChange = function(value) settings.bar.height = math.floor(value) end,
                    disabled = function() return isDisabled() or not settings.enabled end
                })

                local barTexture = dropdown({
                    label = "Bar texture",
                    values = statusBarValues,
                    get = function() return settings.bar.texture end,
                    onChange = function(value) settings.bar.texture = value end,
                    disabled = function() return isDisabled() or not settings.enabled end
                })

                y = row(y, { barWidth, barHeight, barTexture })

                if ability.kind == nil then
                    local barIconEnabled = checkbox({
                        text = "Enable ability icon",
                        labelTop = true,
                        get = function() return settings.bar.iconEnabled ~= false end,
                        onChange = function(value) settings.bar.iconEnabled = value end,
                        disabled = function() return isDisabled() or not settings.enabled end
                    })

                    local barIconSize = slider({
                        label = "Icon size", min = 8, max = 80,
                        get = function() return settings.bar.iconSize end,
                        onChange = function(value) settings.bar.iconSize = math.floor(value) end,
                        disabled = function()
                            return isDisabled()
                                or not settings.enabled
                                or settings.bar.iconEnabled == false
                        end
                    })

                    y = row(y, { barIconEnabled, barIconSize })
                end

                local barBackgroundColor = color({
                    label = "Background color",
                    get = function() return settings.bar.backgroundColor end,
                    onChange = function(r, g, b, a) settings.bar.backgroundColor = {r, g, b, a} end,
                    disabled = function() return isDisabled() or not settings.enabled end
                })

                y = full(y, barBackgroundColor)

                local barFont = dropdown({
                    label = "Font", values = fontValues,
                    get = function() return settings.bar.font.name end,
                    onChange = function(value) settings.bar.font.name = value end,
                    disabled = function() return isDisabled() or not settings.enabled end
                })

                local barFontSize = slider({
                    label = "Font size", min = 8, max = 40,
                    get = function() return settings.bar.font.size end,
                    onChange = function(value) settings.bar.font.size = math.floor(value) end,
                    disabled = function() return isDisabled() or not settings.enabled end
                })

                local barFontOutline = dropdown({
                    label = "Font outline",
                    values = OUTLINE_VALUES,
                    sorting = OUTLINE_SORTING,
                    get = function() return settings.bar.font.outline end,
                    onChange = function(value) settings.bar.font.outline = value end,
                    disabled = function() return isDisabled() or not settings.enabled end
                })

                y = row(y, { barFont, barFontSize, barFontOutline })
            end
        end

        -----------------------------------------------------------------------
        -- Text
        -----------------------------------------------------------------------

        y = section(y, "Text")

        local enableText = rebuildCheckbox({
            text = "Enable text",
            labelTop = true,
            get = function() return settings.text.enabled end,
            onChange = function(value) settings.text.enabled = value end,
            disabled = function()
                return isDisabled() or not settings.enabled
            end
        })

        -- the row's own tick in the overview is this switch
        if inOverview("text") then
            enableText.frame:Hide()
        else
            y = full(y, enableText)
        end

        if settings.text.enabled then
            if settings.text.unattached then
                y = T:XYOffsetControls(rightPanel, y, widthPx, {
                    tracker = tracker,
                    getPosition = function()
                        return abilityMod:GetTextPosition(spellID)
                    end,
                    setPosition = function(position)
                        abilityMod:SaveTextPosition(spellID, position)
                    end,
                    disabled = function()
                        return isDisabled() or not settings.enabled
                    end,
                    xInputLabel = "Text X value",
                    yInputLabel = "Text Y value"
                })
            end

            local textSeconds = slider({
                label = "Seconds before", min = 1, max = 30,
                get = function() return settings.text.secondsBefore end,
                onChange = function(value) settings.text.secondsBefore = math.floor(value) end,
                disabled = function() return isDisabled() or not settings.enabled end
            })

            local textDelay = slider({
                label = "Delay by", min = 0, max = 30,
                get = function() return settings.text.delayBy end,
                onChange = function(value) settings.text.delayBy = math.floor(value) end,
                disabled = function() return isDisabled() or not settings.enabled end
            })

            y = row(y, { textSeconds, textDelay })

            local showOneDecimal = checkbox({
                text = "Show one decimal",
                labelTop = true,
                get = function()
                    return settings.text.showOneDecimal ~= false
                end,
                onChange = function(value)
                    settings.text.showOneDecimal = value
                end,
                disabled = function()
                    return isDisabled() or not settings.enabled
                end
            })

            y = full(y, showOneDecimal)

            local textMessage = editBox({
                label = "Text message",
                get = function() return settings.text.message end,
                onChange = function(value) settings.text.message = value end,
                disabled = function() return isDisabled() or not settings.enabled end
            })

            y = full(y, textMessage)

            local overrideTextAppearance = rebuildCheckbox({
                text = "Override default text appearance",
                labelTop = true,
                get = function() return settings.text.overrideAppearance end,
                onChange = function(value)
                    if value
                        and not settings.text.overrideAppearanceInitialized
                    then
                        copyDefaultTextAppearance(
                            abilityMod,
                            bossKey,
                            settings.text
                        )
                        settings.text.overrideAppearanceInitialized = true
                    end

                    settings.text.overrideAppearance = value
                end,
                disabled = function() return isDisabled() or not settings.enabled end
            })

            y = full(y, overrideTextAppearance)

            if settings.text.overrideAppearance then
                local textFont = dropdown({
                    label = "Font", values = fontValues,
                    get = function() return settings.text.font.name end,
                    onChange = function(value) settings.text.font.name = value end,
                    disabled = function() return isDisabled() or not settings.enabled end
                })

                local textFontSize = slider({
                    label = "Font size", min = 8, max = 72,
                    get = function() return settings.text.font.size end,
                    onChange = function(value) settings.text.font.size = math.floor(value) end,
                    disabled = function() return isDisabled() or not settings.enabled end
                })

                local textFontOutline = dropdown({
                    label = "Font outline",
                    values = OUTLINE_VALUES,
                    sorting = OUTLINE_SORTING,
                    get = function() return settings.text.font.outline end,
                    onChange = function(value) settings.text.font.outline = value end,
                    disabled = function() return isDisabled() or not settings.enabled end
                })

                y = row(y, { textFont, textFontSize, textFontOutline })
            end
        end

        -----------------------------------------------------------------------
        -- Audio
        -----------------------------------------------------------------------

        y = section(y, "Audio")

        local enableAudio = rebuildCheckbox({
            text = "Enable audio",
            labelTop = true,

            get = function()
                return settings.audio.enabled
            end,

            onChange = function(value)
                settings.audio.enabled = value
            end,

            disabled = function()
                return isDisabled()
                    or not settings.enabled
            end
        })

        -- the row's own tick in the overview is this switch
        if inOverview("audio") then
            enableAudio.frame:Hide()
        else
            y = full(y, enableAudio)
        end

        if settings.audio.enabled then
        local audioSeconds = slider({
            label = "Seconds before",
            min = 1,
            max = 30,

            get = function()
                return settings.audio.secondsBefore
            end,

            onChange = function(value)
                settings.audio.secondsBefore =
                    math.floor(value)
            end,

            disabled = function()
                return isDisabled()
                    or not settings.enabled
                    or not settings.audio.enabled
            end
        })

        local audioDelay = slider({
            label = "Delay by",
            min = 0,
            max = 30,

            get = function()
                return settings.audio.delayBy
            end,

            onChange = function(value)
                settings.audio.delayBy =
                    math.floor(value)
            end,

            disabled = function()
                return isDisabled()
                    or not settings.enabled
                    or not settings.audio.enabled
            end
        })

        y = row(y, {
            audioSeconds,
            audioDelay
        })

        local audioMode = dropdown({
            label = "Audio type",
            values = AUDIO_MODE_VALUES,
            sorting = AUDIO_MODE_SORTING,

            get = function()
                return settings.audio.mode
            end,

            onChange = function(value)
                settings.audio.mode = value
            end,

            disabled = function()
                return isDisabled()
                    or not settings.enabled
                    or not settings.audio.enabled
            end
        })

        local audioCountdown = checkbox({
            text = "Countdown every second",
            labelTop = true,

            get = function()
                return settings.audio.countdown
            end,

            onChange = function(value)
                settings.audio.countdown = value
            end,

            disabled = function()
                return isDisabled()
                    or not settings.enabled
                    or not settings.audio.enabled
                    or settings.audio.mode ~= "tts"
            end
        })

        y = row(y, {
            audioMode,
            audioCountdown
        })

        local ttsText = editBox({
            label = "Text to Speech message",

            get = function()
                return settings.audio.ttsText
            end,

            onChange = function(value)
                settings.audio.ttsText = value
            end,

            disabled = function()
                return isDisabled()
                    or not settings.enabled
                    or not settings.audio.enabled
                    or settings.audio.mode ~= "tts"
            end
        })

        local voiceID = dropdown({
    label = "TTS voice",

    values = function()
        return E:GetModule("BossMods")
            .Alerts:GetTTSVoices()
    end,

    get = function()
        return settings.audio.voiceID or 0
    end,

    onChange = function(value)
        settings.audio.voiceID =
            tonumber(value) or 0

        E:GetModule("BossMods")
            .Alerts:SpeakTTS({
                text = "Voice test",
                voiceID = settings.audio.voiceID
            })
    end,

    disabled = function()
        return isDisabled()
            or not settings.enabled
            or not settings.audio.enabled
            or settings.audio.mode ~= "tts"
    end
})

        y = row(y, {
            ttsText,
            voiceID
        })

        local soundName = dropdown({
    label = "Sound file",

    values = function()
        return E:GetModule("BossMods")
            .Alerts:GetSoundOptions()
    end,

    get = function()
        return settings.audio.sound
    end,

    onChange = function(value)
        settings.audio.sound = value
    end,

    playSample = function(value)
        E:GetModule("BossMods")
            .Alerts:PlaySound({
                name = value,
                channel =
                    settings.audio.channel
                    or "Master"
            })
    end,

    disabled = function()
        return isDisabled()
            or not settings.enabled
            or not settings.audio.enabled
            or settings.audio.mode ~= "sound"
    end
})

        local soundChannel = dropdown({
            label = "Sound channel",
            values = SOUND_CHANNEL_VALUES,
            sorting = SOUND_CHANNEL_SORTING,

            get = function()
                return settings.audio.channel
            end,

            onChange = function(value)
                settings.audio.channel = value
            end,

            disabled = function()
                return isDisabled()
                    or not settings.enabled
                    or not settings.audio.enabled
                    or settings.audio.mode ~= "sound"
            end
        })

        y = row(y, {
            soundName,
            soundChannel
        })

        end

        -- back on the page: the open row has its height now
        rightPanel:SetHeight(math.max(1, y))
        rightPanel, widthPx = pagePanel, pageWidth
        overview._relayout()
        y = overviewY + (overview.frame:GetHeight() or 0) + ROW_GAP
    end

    local totalHeight = math.max(y + 10, 1)
    rightPanel:SetHeight(totalHeight)

    local api
    api = {
        height = totalHeight,
        minHeight = totalHeight,

        SetHeight = function(selfOrHeight, maybeHeight)
            local nextHeight = tonumber(selfOrHeight == api and maybeHeight or selfOrHeight)
            api.height = math.max(totalHeight, nextHeight or totalHeight)
            rightPanel:SetHeight(api.height)
        end,

        Refresh = tracker.refresh,

        SetUnlocked = function(value)
            if unlockCtrl then
                unlockCtrl:SetUnlocked(value)
            end
        end,

        Release = function()
            if abilityMod.positionChangedCallback
                == positionChangedCallback
            then
                abilityMod.positionChangedCallback = nil
            end

            for _, handle in ipairs(positionHandles) do
                if handle and handle.Release then
                    handle.Release()
                end
            end

            if unlockCtrl then
                unlockCtrl:Release()
            end

            tracker.release()
        end
    }
    return api
end

-------------------------------------------------------------------------------
-- Register Ability Alerts for every boss served by the compatibility module.
-------------------------------------------------------------------------------

local function createBossBuilder(bossKey, moduleName)
    return function(rightPanel, assignmentMod, isDisabled, requestLayout)
        local abilityMod =
            E:GetModule(moduleName or MODULE_NAME, true)

        if not abilityMod then
            return {}
        end

        local currentBody
        local released = false

        local proxy = {
            height = 1,
            minHeight = 1
        }
        local requestedHeight

        local function syncHeight()
            if currentBody
                and currentBody.SetHeight
                and requestedHeight
            then
                local ok = pcall(currentBody.SetHeight, currentBody, requestedHeight)
                if not ok then
                    pcall(currentBody.SetHeight, requestedHeight)
                end
            end

            proxy.height =
                currentBody and currentBody.height
                or rightPanel:GetHeight()
                or 1
            proxy.minHeight =
                currentBody and currentBody.minHeight
                or proxy.minHeight
                or 1

            rightPanel:SetHeight(math.max(1, proxy.height))
        end

        local function requestOwnerLayout()
            if type(requestLayout) == "function" then
                requestLayout()
            end
        end

        local function rebuildCurrentPage()
            if released then
                return
            end

            local keepUnlocked =
                abilityMod.editMode
                and abilityMod.editModeBossKey == bossKey

            if currentBody and currentBody.Release then
                currentBody.Release()
            end

            currentBody = buildAbilityAlertsBody(
                rightPanel,
                abilityMod,
                isDisabled,
                0,
                rebuildCurrentPage,
                bossKey
            )

            if keepUnlocked
                and currentBody
                and currentBody.SetUnlocked
            then
                currentBody.SetUnlocked(true)
            end

            syncHeight()
            requestOwnerLayout()
            C_Timer.After(0, function()
                if not released then
                    requestOwnerLayout()
                end
            end)
        end

        rebuildCurrentPage()

        proxy.SetHeight = function(selfOrHeight, maybeHeight)
            requestedHeight = tonumber(selfOrHeight == proxy and maybeHeight or selfOrHeight)
            syncHeight()
        end

        proxy.Refresh = function()
            if currentBody
                and currentBody.Refresh
            then
                local result = currentBody.Refresh()
                syncHeight()
                requestOwnerLayout()
                return result
            end
        end

        proxy.Release = function()
            released = true

            if currentBody
                and currentBody.Release
            then
                currentBody.Release()
            end

            currentBody = nil
        end

        return proxy
    end
end

for _, bossFeature in ipairs(BOSS_FEATURES) do
    BossMods.settingsBuilders[bossFeature.featureKey] =
        createBossBuilder(bossFeature.bossKey, bossFeature.moduleName)
end
