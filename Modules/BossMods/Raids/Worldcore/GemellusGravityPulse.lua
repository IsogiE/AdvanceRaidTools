local E, L = unpack(ART)
local CreateFrame = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/GemellusGravityPulse")
local BossMods = E:GetModule("BossMods")
local MODULE_NAME = "BossMods_GemellusGravityPulse"
local ENCOUNTER_ID, TIMER_KEY = 3545, 1318160

E:RegisterModuleDefaults(MODULE_NAME, {
    enabled = true, width = 320, height = 28,
    position = {point = "CENTER", x = 0, y = 120},
    font = {name = "Friz Quadrata TT", size = 20, outline = "OUTLINE"}
})
local Mod = E:NewModule(MODULE_NAME, "AceEvent-3.0")
BossMods.DisplayTemplates:Register(MODULE_NAME, "position", {
    category = "bar", label = L["BossMods_GemellusGravityPulse"],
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
    local now, deadline = GetTime(), nil
    for text, bar in pairs(self.bars or {}) do
        if bar.deadline <= now then
            self.postEndsAt = math.max(self.postEndsAt or 0, bar.deadline + 4)
            self.bars[text] = nil
        elseif not deadline or bar.deadline < deadline then
            deadline = bar.deadline
        end
    end
    local post = self.postEndsAt and self.postEndsAt > now
    local remaining = post and self.postEndsAt - now or deadline and deadline - now
    if self.editMode or self.previewMode then
        local elapsed = (now - (self.previewStartedAt or now)) % 9
        post = elapsed >= 5
        remaining = post and 9 - elapsed or 5 - elapsed
    end
    if remaining and (post or remaining <= 5) then
        self.display:SetValue(remaining / (post and 4 or 5))
        self.display:SetMarker(post and 0.75 or nil)
        self.display:SetColor(post and 0.2 or 1, post and 0.65 or 0.8, post and 1 or 0.1, 1)
        if post then
            self.display:SetLabel(L["BossMods_GemellusGravityPulse"])
            self.display:SetRight(string.format("%.1f", remaining))
        else
            self.display:SetLabel(string.format(L["BossMods_GemellusPushbackCountdown"], remaining))
            self.display:SetRight("")
        end
        self.display:Show()
    else
        self.display:Hide()
    end
    self.updateFrame:SetShown(self.editMode or self.previewMode or post or next(self.bars or {}) ~= nil)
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
    self.postEndsAt = nil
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
        or moduleInfo.moduleName ~= "Gemellus Prime" then return end
    duration = tonumber(duration)
    if not duration or duration < 0 or not text then return end
    self.bars[text] = {deadline = GetTime() + duration, module = moduleInfo}
    self:Refresh()
end

function Mod:OnBarStop(text, moduleInfo)
    local bar = self.bars and self.bars[text]
    if not self.encounterActive or not bar or bar.module ~= moduleInfo then return end
    self.bars[text] = nil
    self.postEndsAt = GetTime() + 4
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
        owner = "GemellusGravityPulse", spellKeys = {TIMER_KEY},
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

E:RegisterBossModFeature("GemellusGravityPulse", {
    tab = "Worldcore", order = 10, moduleName = MODULE_NAME,
    bossKey = "GemellusPrime", bossLabelKey = "BossMods_WC_Boss_GemellusPrime", bossOrder = 50,
    labelKey = "BossMods_GemellusGravityPulse", descKey = "BossMods_GemellusGravityPulseDesc"
})
