local E, L = unpack(ART)
local T = E.Templates

-- Share main + editor UI
ART.RaidGroupsUI = ART.RaidGroupsUI or {}
local RGUI = ART.RaidGroupsUI

local function Mod()
    return E:GetModule("RaidGroups", true)
end

function RGUI:ShowSavePresetPrompt(parent, onAccepted)
    local m = Mod()
    if not m then
        return
    end
    E:Prompt({
        key = "ART_RG_SAVE_PRESET",
        title = L["RG_SaveAsPreset"],
        text = L["RG_PromptSaveName"],
        parent = parent,
        input = {
            default = "",
            maxLetters = 48,
            highlight = true
        },
        onAccept = function(val)
            local name = strtrim(val or "")
            if name == "" then
                return
            end
            local ok, err = m:SaveCurrentSlotsAsPreset(name)
            if not ok then
                if err then
                    E:Printf(err)
                end
                return
            end
            if onAccepted then
                onAccepted(name)
            end
        end
    })
end

function RGUI:ShowRenamePrompt(parent, oldName, onAccepted)
    local m = Mod()
    if not m or not oldName then
        return
    end
    E:Prompt({
        key = "ART_RG_RENAME_PRESET",
        title = L["RG_Rename"],
        text = L["RG_PromptRenameName"],
        parent = parent,
        input = {
            default = oldName,
            maxLetters = 48,
            highlight = true
        },
        onAccept = function(val)
            local newName = strtrim(val or "")
            if newName == "" or newName == oldName then
                return
            end
            local ok, err = m:RenamePreset(oldName, newName)
            if not ok then
                if err then
                    E:Printf(err)
                end
                return
            end
            if onAccepted then
                onAccepted(newName)
            end
        end
    })
end

function RGUI:ShowDeleteConfirm(parent, name, onAccepted)
    local m = Mod()
    if not m or not name then
        return
    end
    E:Confirm({
        key = "ART_RG_DELETE_PRESET",
        title = L["RG_Delete"],
        text = L["RG_ConfirmDelete"]:format(name),
        parent = parent,
        onAccept = function()
            m:DeletePreset(name)
            if onAccepted then
                onAccepted(name)
            end
        end
    })
end

-- Single-preset import
function RGUI:ShowImportPrompt(parent, onAccepted)
    local m = Mod()
    if not m then
        return
    end
    E:PromptMultiline({
        key = "ART_RG_IMPORT_PRESET",
        title = L["Import"],
        text = L["RG_PromptImport"],
        parent = parent,
        input = {
            multiline = 8,
            default = "",
            maxLetters = 200000
        },
        onAccept = function(raw)
            local text = strtrim(raw or "")
            if text == "" then
                return
            end
            local imported, errors, importedNames = m:BulkImport(text)
            if imported > 0 then
                E:Printf(L["RG_BulkImportedN"]:format(imported))
            end
            for _, err in ipairs(errors or {}) do
                E:Printf("|cffff4040%s|r", err)
            end
            if onAccepted and imported > 0 then
                onAccepted(importedNames and importedNames[1], importedNames)
            end
        end
    })
end

function RGUI:ShowExportViewer(parent, preset)
    local m = Mod()
    if not m or not preset then
        return
    end
    if type(preset) == "string" then
        preset = m:GetPresetByName(preset)
        if not preset then
            return
        end
    end
    E:ShowText({
        key = "ART_RG_EXPORT_PRESET",
        title = preset.name or "Preset",
        parent = parent,
        viewer = {
            text = m:ExportPresetString(preset) or "",
            lines = 12
        }
    })
end

function RGUI:ShowRosterViewer(parent, text)
    E:ShowText({
        key = "ART_RG_EXPORT_ROSTER",
        title = L["RG_ExportRoster"],
        parent = parent,
        viewer = {
            text = text or "",
            lines = 12
        }
    })
end

-- Settings panel
local selectedPreset
local TOOLTIP_ANCHOR = "ANCHOR_CURSOR"

local function presetCount()
    local m = Mod()
    return m and #m:GetPresets() or 0
end

local function presetValues()
    local t = {}
    local m = Mod()
    if m then
        for _, p in ipairs(m:GetPresets()) do
            t[p.name] = p.name
        end
    end
    return t
end

-- Popup anchor
local function popupParent()
    return E.OptionsUI and E.OptionsUI:GetMainFrame()
end

local function openEditor()
    if E.OpenRaidGroups then
        E:OpenRaidGroups()
    end
end

local function isModuleDisabled()
    local m = Mod()
    return not m or not m:IsEnabled()
end

-- The page hosts the Raid Groups editor (RaidGroupsEditor.lua).
local EDITOR_MIN_H = 452

local function editorArgs()
    return {
        editor = {
            order = 10,
            width = "full",
            fillViewport = true,
            minHeight = EDITOR_MIN_H,
            build = function(parent)
                local host = CreateFrame("Frame", nil, parent)
                host:SetHeight(EDITOR_MIN_H)
                local function attach()
                    local m = Mod()
                    if not (m and m.BuildEditor) then
                        return
                    end
                    local editor = m:BuildEditor()
                    if not m:IsEnabled() then
                        editor:Hide()
                        return
                    end
                    if editor:GetParent() ~= host then
                        editor:SetParent(host)
                    end
                    editor:ClearAllPoints()
                    editor:SetAllPoints(host)
                    editor:Show()
                    if editor._layout then
                        editor._layout()
                    end
                end
                host:SetScript("OnShow", attach)
                host:SetScript("OnSizeChanged", function()
                    local m = Mod()
                    local editor = m and m._editor
                    if editor and editor:GetParent() == host and editor._layout then
                        editor._layout()
                    end
                end)
                if host:IsVisible() then
                    attach()
                end
                return {
                    frame = host,
                    height = EDITOR_MIN_H,
                    minHeight = EDITOR_MIN_H,
                    fullWidth = true,
                    fillViewport = true,
                    Refresh = function()
                        if host:IsVisible() then
                            attach()
                        end
                    end
                }
            end
        }
    }
end

local function dangerArgs()
    return {
        dangerHeader = {
            order = 900,
            hidden = function()
                return presetCount() == 0
            end,
            build = function(parent)
                return T:Header(parent, {
                    text = L["RG_DangerZone"]
                })
            end
        },

        deleteAll = {
            order = 901,
            width = "full",
            hidden = function()
                return presetCount() == 0
            end,
            build = function(parent)
                return T:Button(parent, {
                    text = L["RG_DeleteAll"],
                    tooltip = {
                        title = L["RG_DeleteAll"],
                        desc = L["RG_DeleteAllDesc"]
                    },
                    tooltipAnchor = TOOLTIP_ANCHOR,
                    confirm = L["RG_DeleteAllConfirm"],
                    confirmTitle = L["RG_DeleteAll"],
                    onClick = function()
                        local m = Mod()
                        if not m then
                            return
                        end
                        local list = m:GetPresets()
                        for i = #list, 1, -1 do
                            list[i] = nil
                        end
                        E:SendMessage("ART_RAIDGROUPS_PRESETS_CHANGED")
                    end,
                    disabled = isModuleDisabled
                })
            end
        }
    }
end

-- Panel core
local function buildPanel()
    local mod = Mod()
    if not mod then
        return {
            type = "group",
            name = L["RaidGroups"],
            args = {
                notice = {
                    order = 1,
                    build = function(parent)
                        return T:Description(parent, {
                            text = L["LoadModule"],
                            sizeDelta = 1
                        })
                    end
                }
            }
        }
    end

    return {
        type = "group",
        name = L["RaidGroups"],
        args = T:MergeArgs(editorArgs(), dangerArgs())
    }
end

E:RegisterOptions("RaidGroups", 30, buildPanel, {
    core = true
})

local RaidGroupSettingsEvents = E:NewCallbackHandle()

-- Keep the panel's selection in sync with the underlying preset list
RaidGroupSettingsEvents:RegisterMessage("ART_RAIDGROUPS_PRESETS_CHANGED", function(_, touchedName)
    local m = Mod()
    if touchedName and m and m:GetPresetByName(touchedName) then
        selectedPreset = touchedName
    elseif selectedPreset and m and not m:GetPresetByName(selectedPreset) then
        selectedPreset = nil
    end
    if E.OptionsUI and E.OptionsUI.QueueRefresh then
        E.OptionsUI:QueueRefresh("all")
    elseif E.RefreshOptions then
        E:RefreshOptions()
    end
end)
