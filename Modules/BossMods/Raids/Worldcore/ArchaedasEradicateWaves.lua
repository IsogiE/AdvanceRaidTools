local E, L = unpack(ART)
local CreateFrame = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/ArchaedasEradicateWaves")
local BossMods = E:GetModule("BossMods")
local MODULE_NAME = "BossMods_ArchaedasEradicateWaves"
local ENCOUNTER_ID, TIMER_KEY = 3546, 1333721

E:RegisterModuleDefaults(MODULE_NAME, {
    enabled = true, width = 320, height = 28,
    position = {point = "CENTER", x = 0, y = 120},
    font = {name = "Friz Quadrata TT", size = 20, outline = "OUTLINE"}
})
local Mod = E:NewModule(MODULE_NAME, "AceEvent-3.0")
BossMods.DisplayTemplates:Register(MODULE_NAME, "position", {
    category = "bar", label = L["BossMods_ArchaedasEradicateWaves"],
    defaultPosition = {point = "CENTER", x = 0, y = 120}
})

function Mod:GetBarConfig()
    local font = self.db.font
    return {
        parent = UIParent, size = {w = self.db.width, h = self.db.height},
        statusBar = {texture = "Clean", color = {1, 0.8, 0.1, 1}},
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
    local now = GetTime()
    for text, bar in pairs(self.bars or {}) do
        if bar.deadline <= now then
            -- Start the five-second wave window at the original timer expiry.
            self.endsAt = math.max(self.endsAt or 0, bar.deadline + 5)
            self.bars[text] = nil
        end
    end
    local active = self.endsAt and self.endsAt > now
    local remaining = active and self.endsAt - now
    if self.editMode or self.previewMode then
        remaining = 5 - (now - (self.previewStartedAt or now)) % 5
    end
    if remaining then
        self.display:SetValue(math.min(1, remaining / 5))
        self.display:SetMarker(nil)
        self.display:SetLabel("")
        self.display:SetRight(string.format(L["BossMods_ArchaedasWavesIn"], remaining))
        self.display:Show()
    else
        self.display:Hide()
    end
    self.updateFrame:SetShown(self.editMode or self.previewMode or active or next(self.bars or {}) ~= nil)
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
    self.bars = {}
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

function Mod:OnBarStart(key, text, duration, moduleInfo)
    if not self.encounterActive or key ~= TIMER_KEY or not moduleInfo
        or moduleInfo.moduleName ~= "Echo of Archaedas" then return end
    duration = tonumber(duration)
    if not duration or duration < 0 or not text then return end
    self.bars[text] = {deadline = GetTime() + duration, module = moduleInfo}
    self:Refresh()
end

function Mod:OnBarStop(text, moduleInfo)
    local bar = self.bars and self.bars[text]
    if not self.encounterActive or not bar or bar.module ~= moduleInfo then return end
    self.bars[text] = nil
    -- If the bar stops at/after the trigger point before our next update,
    -- preserve the original deadline. Early cancellations do not trigger it.
    if GetTime() >= bar.deadline then
        self.endsAt = math.max(self.endsAt or 0, bar.deadline + 5)
    end
    self:Refresh()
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
    self:RegisterMessage("ART_PROFILE_CHANGED", "Refresh")
    self:RegisterMessage("ART_MEDIA_UPDATED", "Refresh")
    self.subscription = BossMods.BigWigs:Subscribe({
        owner = "ArchaedasEradicateWaves", spellKeys = {TIMER_KEY},
        onStartBar = function(...) self:OnBarStart(...) end,
        onStopBar = function(...) self:OnBarStop(...) end
    })
end

function Mod:OnDisable()
    if self.subscription then self.subscription:Unsubscribe(); self.subscription = nil end
    self:UnregisterAllEvents()
    self:UnregisterAllMessages()
    self:OnEncounterEnd()
end

E:RegisterBossModFeature("ArchaedasEradicateWaves", {
    tab = "Worldcore", order = 20, moduleName = MODULE_NAME,
    bossKey = "EchoOfArchaedas", bossLabelKey = "BossMods_WC_Boss_EchoOfArchaedas", bossOrder = 70,
    labelKey = "BossMods_ArchaedasEradicateWaves", descKey = "BossMods_ArchaedasEradicateWavesDesc"
})
