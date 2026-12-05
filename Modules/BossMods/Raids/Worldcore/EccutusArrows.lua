local E, L = unpack(ART)
local CreateFrame, C_Timer = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/EccutusArrows")
local BossMods = E:GetModule("BossMods")
local MODULE_NAME = "BossMods_EccutusArrows"
local ENCOUNTER_ID = 3542

E:RegisterModuleDefaults(MODULE_NAME, {
    enabled = true,
    position = {point = "CENTER", x = 0, y = 120},
    font = {name = "Friz Quadrata TT", size = 40, outline = "OUTLINE"}
})
local Mod = E:NewModule(MODULE_NAME, "AceEvent-3.0")
BossMods.DisplayTemplates:Register(MODULE_NAME, "position", {
    category = "text", label = L["BossMods_EccutusArrows"],
    defaultPosition = {point = "CENTER", x = 0, y = 120}
})

function Mod:EnsureDisplay()
    if self.display then return end
    self.display = BossMods.Engines.TextAlert({parent = UIParent, strata = "HIGH", font = self.db.font})
    self.display.frame:SetScript("OnUpdate", function() self:UpdateText() end)
    BossMods.DisplayTemplates:Place(self, "position", self.display.frame)
end

function Mod:GetAnchor()
    self:EnsureDisplay()
    return self.display.frame
end

function Mod:UpdateText()
    local remaining = self.endsAt and self.endsAt - GetTime() or 0
    if self.editMode or self.previewMode then remaining = 10 end
    if remaining <= 0 then
        self.endsAt = nil
        self.display:Hide()
        return
    end
    local text = string.format(L["BossMods_EccutusArrowsCountdown"], math.ceil(remaining))
    if text ~= self.lastText then self.display:SetText(text); self.lastText = text end
    self.display:Show()
end

function Mod:Refresh()
    self:EnsureDisplay()
    self.display:Apply({parent = UIParent, strata = "HIGH", font = self.db.font})
    BossMods.DisplayTemplates:Place(self, "position", self.display.frame)
    self:UpdateText()
end

function Mod:SavePosition(position)
    self.db.position = position
    self:Refresh()
end

function Mod:SetEditMode(value)
    self.editMode = value == true
    self:Refresh()
end

function Mod:SetPreviewMode(value)
    self.previewMode = value == true
    self:Refresh()
end

function Mod:CancelPending()
    for _, pending in pairs(self.pendingBars or {}) do pending.timer:Cancel() end
    self.pendingBars = {}
end

function Mod:Reset()
    self:CancelPending()
    self.endsAt, self.lastText = nil, nil
    self.completedCounts = {}
    self.editMode, self.previewMode = false, false
    if self.display then self.display:Hide() end
end

function Mod:OnEncounterStart(_, encounterID)
    self:Reset()
    self.encounterActive = encounterID == ENCOUNTER_ID
end

function Mod:OnEncounterEnd()
    self.encounterActive = false
    self:Reset()
end

function Mod:OnBarTimer(key, text, duration, count, moduleInfo)
    if not self.encounterActive or key ~= "matrix_clears"
        or not moduleInfo or moduleInfo.moduleName ~= "Forgewatcher Eccutus" then return end
    count = tonumber(count)
    if count ~= 4 and count ~= 5 and count ~= 6 then return end
    if self.completedCounts[count] then return end
    duration = tonumber(duration)
    if not duration or duration < 0 then return end
    if self.pendingBars[count] then self.pendingBars[count].timer:Cancel() end
    local pending = {text = text, module = moduleInfo, deadline = GetTime() + duration}
    self.pendingBars[count] = pending
    pending.timer = C_Timer.NewTimer(duration, function()
        if self.pendingBars[count] ~= pending or not self.encounterActive then return end
        self.pendingBars[count] = nil
        self.completedCounts[count] = true
        self.endsAt = pending.deadline + 10
        self:Refresh()
    end)
end

function Mod:OnBarStop(text, moduleInfo)
    for count, pending in pairs(self.pendingBars or {}) do
        if pending.text == text and pending.module == moduleInfo
            and GetTime() < pending.deadline then
            pending.timer:Cancel()
            self.pendingBars[count] = nil
        end
    end
end

function Mod:OnEnable()
    self:Refresh()
    self:RegisterEvent("ENCOUNTER_START", "OnEncounterStart")
    self:RegisterEvent("ENCOUNTER_END", "OnEncounterEnd")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnEncounterEnd")
    self:RegisterMessage("ART_PROFILE_CHANGED", "Refresh")
    self:RegisterMessage("ART_MEDIA_UPDATED", "Refresh")
    self.subscription = BossMods.BigWigs:Subscribe({
        owner = "EccutusArrows", spellKeys = {"matrix_clears"},
        onTimer = function(key, text, duration, maxTime, count, icon, isApprox, isBarEnabled, moduleInfo)
            self:OnBarTimer(key, text, duration, count, moduleInfo)
        end,
        onStopBar = function(...) self:OnBarStop(...) end
    })
end

function Mod:OnDisable()
    if self.subscription then self.subscription:Unsubscribe(); self.subscription = nil end
    self:UnregisterAllEvents()
    self:UnregisterAllMessages()
    self:OnEncounterEnd()
end

E:RegisterBossModFeature("EccutusArrows", {
    tab = "Worldcore", order = 30, moduleName = MODULE_NAME,
    bossKey = "Eccutus", bossLabelKey = "BossMods_WC_Boss_Eccutus", bossOrder = 30,
    labelKey = "BossMods_EccutusArrows", descKey = "BossMods_EccutusArrowsDesc"
})
