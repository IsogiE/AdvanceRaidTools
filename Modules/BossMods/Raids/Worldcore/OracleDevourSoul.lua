local E = unpack(ART)
local CreateFrame, C_Timer, hooksecurefunc = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/OracleDevourSoul")
local BossMods = E:GetModule("BossMods")
local Engines = BossMods.Engines
local MODULE_NAME = "BossMods_OracleDevourSoul"
local ENCOUNTER_ID = 3544
local INSTANCE_ID = 3051
local APPLY_DELAY = 4
local WINDOW = 20
local OPENERS = {
    [15] = {
        {durations = {6, 12, 16, 24, 46}, track = 24},
        {durations = {20, 28, 40, 60}, track = 40}
    },
    [16] = {
        {durations = {5, 8, 12, 18, 24, 36}, track = 12}
    }
}
local AURA = {
    filter = "HARMFUL",
    maxFrameCount = 1,
    reverseSort = true,
    candidateFilters = {isFromPlayerOrPlayerPet = false, isBossAura = false, maxDuration = 20}
}

E:RegisterModuleDefaults(MODULE_NAME, {
    enabled = false, width = 220, rowHeight = 22, spacing = 2,
    font = "PT Sans Narrow", fontSize = 12, texture = "Clean", previewRows = 4,
    position = {point = "CENTER", x = 0, y = 120}
})
local Mod = E:NewModule(MODULE_NAME, "AceEvent-3.0", "AceTimer-3.0")

local function isInInstance()
    local _, _, _, _, _, _, _, mapID = GetInstanceInfo()
    return mapID == INSTANCE_ID
end

function Mod:GetSettings()
    return Engines.FilteredAuraListSettings(self.db)
end

function Mod:Refresh(force)
    if not self:IsEnabled() or not Engines.CanConfigureUnitFrameAuras() then return end
    local active = self.editMode or isInInstance()
    if not self.display then
        if not active and not force then return end
        self.display = Engines.FilteredAuraList({
            aura = AURA,
            getSettings = function() return self:GetSettings() end,
            getMembers = Engines.FilteredAuraListMembers
        })
        self.display:SetVisible(self.windowOpen)
    end
    self.display:SetActive(active)
    E:ApplyFramePosition(self.display.frame, self.db.position)
end

function Mod:ScheduleRefresh()
    if self.refreshTimer then return end
    self.refreshTimer = C_Timer.NewTimer(0, function()
        self.refreshTimer = nil
        self:Refresh()
    end)
end

function Mod:SetWindowOpen(value)
    self.windowOpen = value == true
    if self.display then self.display:SetVisible(self.windowOpen) end
end

function Mod:CancelWindows()
    for _, timer in ipairs(self.windowTimers) do self:CancelTimer(timer) end
    wipe(self.windowTimers)
    self:SetWindowOpen(false)
end

function Mod:ScheduleWindow()
    self.windowTimers[#self.windowTimers + 1] = self:ScheduleTimer(function()
        self:SetWindowOpen(true)
    end, APPLY_DELAY)
    self.windowTimers[#self.windowTimers + 1] = self:ScheduleTimer(function()
        self:SetWindowOpen(false)
    end, APPLY_DELAY + WINDOW)
end

function Mod:OnEncounterStart(_, encounterID, _, difficultyID)
    self:CancelWindows()
    self.openers = nil
    if encounterID ~= ENCOUNTER_ID then return end
    self:SetEditMode(false)
    self.openers = OPENERS[tonumber(difficultyID)]
    self.chain:Evaluate()
end

function Mod:OnEncounterEnd()
    self.openers = nil
    self.chain:Reset()
    self:CancelWindows()
end

function Mod:OnTimelineAdded(_, info)
    self.chain:OnAdded(info)
end

function Mod:OnTimelineStateChanged(_, eventID)
    self.chain:OnStateChanged(eventID)
end

function Mod:SetEditMode(value)
    self.editMode = value == true
    self:Refresh(true)
    if self.display then self.display:SetEditMode(self.editMode) end
end

function Mod:SavePosition(position)
    self.db.position = {point = position.point, x = position.x, y = position.y}
    self:Refresh()
end

function Mod:OnInitialize()
    self.windowTimers = {}
    self.windowOpen = false
    self.editMode = false
    self.chain = Engines.TimelineChain({
        getOpeners = function() return self.openers end,
        onFinished = function() self:ScheduleWindow() end
    })
end

function Mod:OnEnable()
    E:CancelRunWhenOutOfCombat(MODULE_NAME)
    local function refresh() self:ScheduleRefresh() end
    self:RegisterEvent("ENCOUNTER_START", "OnEncounterStart")
    self:RegisterEvent("ENCOUNTER_END", "OnEncounterEnd")
    if C_EncounterTimeline then
        self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED", "OnTimelineAdded")
        self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", "OnTimelineStateChanged")
    end
    self:RegisterEvent("GROUP_ROSTER_UPDATE", refresh)
    self:RegisterEvent("UNIT_NAME_UPDATE", refresh)
    self:RegisterEvent("PLAYER_ENTERING_WORLD", refresh)
    self:RegisterEvent("PLAYER_REGEN_ENABLED", refresh)
    self:RegisterEvent("READY_CHECK", function() self:Refresh() end)
    self:RegisterMessage("ART_NICKNAME_CHANGED", refresh)
    self:RegisterMessage("ART_PROFILE_CHANGED", refresh)
    self:RegisterMessage("ART_MEDIA_UPDATED", refresh)
    self:Refresh()
end

function Mod:OnDisable()
    self:UnregisterAllEvents()
    self:UnregisterAllMessages()
    self.openers = nil
    self.chain:Reset()
    self:CancelWindows()
    self.editMode = false
    if self.refreshTimer then self.refreshTimer:Cancel(); self.refreshTimer = nil end
    if self.display then self.display:SetEditMode(false); self.display:SetActive(false) end
    E:RunWhenOutOfCombat(MODULE_NAME, function()
        if not self:IsEnabled() and self.display then self.display:SetActive(false) end
    end)
end

E:RegisterBossModFeature("OracleDevourSoul", {
    tab = "Worldcore", order = 10,
    bossKey = "Oracle", bossLabelKey = "BossMods_WC_Boss_Oracle", bossOrder = 60,
    labelKey = "BossMods_OracleDevourSoul", descKey = "BossMods_OracleDevourSoulDesc",
    moduleName = MODULE_NAME
})
