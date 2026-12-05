local E, L = unpack(ART)
local CreateFrame = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/OracleBossTwoHealth")
local BossMods = E:GetModule("BossMods")
local MODULE_NAME = "BossMods_OracleBossTwoHealth"
local ENCOUNTER_ID, DURATION = 3544, 60

E:RegisterModuleDefaults(MODULE_NAME, {
    enabled = true, width = 400, height = 28,
    position = {point = "CENTER", x = 0, y = 160},
    font = {name = "Friz Quadrata TT", size = 20, outline = "OUTLINE"}
})
local Mod = E:NewModule(MODULE_NAME, "AceEvent-3.0")
BossMods.DisplayTemplates:Register(MODULE_NAME, "position", {
    category = "bar", label = L["BossMods_OracleBossTwoHealth"],
    defaultPosition = {point = "CENTER", x = 0, y = 160}
})

function Mod:GetBarConfig()
    local font = self.db.font
    return {
        parent = UIParent, size = {w = self.db.width, h = self.db.height},
        manualFill = true,
        statusBar = {texture = "Clean", color = {0.3, 0.55, 0.92, 1}},
        label = {font = font.name, size = font.size, outline = font.outline},
        right = {font = font.name, size = font.size, outline = font.outline}
    }
end

function Mod:EnsureDisplay()
    if self.display then return end
    self.display = BossMods.Engines.Bar(self:GetBarConfig())
    self.updateFrame = CreateFrame("Frame")
    self.updateFrame:Hide()
    self.updateFrame:SetScript("OnUpdate", function() self:UpdateBar() end)
    BossMods.DisplayTemplates:Place(self, "position", self.display.frame)
end

function Mod:GetAnchor()
    self:EnsureDisplay()
    return self.display.frame
end

function Mod:UpdateBar()
    local preview = self.editMode or self.previewMode
    local remaining
    if preview then
        remaining = DURATION - (GetTime() - (self.previewStartedAt or GetTime())) % DURATION
    elseif self.encounterActive and self.endsAt then
        remaining = self.endsAt - GetTime()
    end
    if not remaining or remaining <= 0 then
        self.endsAt = nil
        self.display:Hide()
        self.updateFrame:Hide()
        return
    end
    if preview then
        self.display.frame:SetMinMaxValues(0, 1)
        self.display.frame:SetValue(math.min(1, remaining / DURATION + 0.12))
    else
        -- Pass secret health values directly to the status bar; do not compare them.
        BossMods.Engines.Shared.PaintUnitHealth(self.display.frame, "boss2")
    end
    self.display:SetMarker(remaining / DURATION)
    self.display:SetLabel("")
    self.display:SetRight(string.format("%.1f", remaining))
    self.display:Show()
    self.updateFrame:Show()
end

function Mod:Refresh()
    self:EnsureDisplay()
    self.display:Apply(self:GetBarConfig())
    BossMods.DisplayTemplates:Place(self, "position", self.display.frame)
    self:UpdateBar()
end

function Mod:SavePosition(position)
    self.db.position = position
    self:Refresh()
end

function Mod:SetEditMode(value)
    self.editMode = value == true
    self.previewStartedAt = GetTime()
    self:Refresh()
end

function Mod:SetPreviewMode(value)
    self.previewMode = value == true
    self.previewStartedAt = GetTime()
    self:Refresh()
end

function Mod:Reset()
    self.endsAt = nil
    self.editMode, self.previewMode = false, false
    if self.display then self.display:Hide() end
    if self.updateFrame then self.updateFrame:Hide() end
end

function Mod:OnEncounterStart(_, encounterID)
    self:Reset()
    self.encounterActive = encounterID == ENCOUNTER_ID
end

function Mod:OnEncounterEnd()
    self.encounterActive = false
    self:Reset()
end

function Mod:OnChannelStart(_, unit)
    if not self.encounterActive or E:SafeString(unit) ~= "boss2" then return end
    self.editMode, self.previewMode = false, false
    self.endsAt = GetTime() + DURATION
    self:Refresh()
end

function Mod:OnChannelStop(_, unit)
    if not self.encounterActive or E:SafeString(unit) ~= "boss2" then return end
    self:Reset()
end

function Mod:OnInitialize()
    self.encounterActive = false
    self:Reset()
end

function Mod:OnEnable()
    self:Refresh()
    self:RegisterEvent("ENCOUNTER_START", "OnEncounterStart")
    self:RegisterEvent("ENCOUNTER_END", "OnEncounterEnd")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnEncounterEnd")
    self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", "OnChannelStart")
    self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", "OnChannelStop")
    self:RegisterMessage("ART_PROFILE_CHANGED", "Refresh")
    self:RegisterMessage("ART_MEDIA_UPDATED", "Refresh")
end

function Mod:OnDisable()
    self:UnregisterAllEvents()
    self:UnregisterAllMessages()
    self:OnEncounterEnd()
end

E:RegisterBossModFeature("OracleBossTwoHealth", {
    tab = "Worldcore", order = 40, moduleName = MODULE_NAME,
    bossKey = "Oracle", bossLabelKey = "BossMods_WC_Boss_Oracle", bossOrder = 60,
    labelKey = "BossMods_OracleBossTwoHealth", descKey = "BossMods_OracleBossTwoHealthDesc"
})
