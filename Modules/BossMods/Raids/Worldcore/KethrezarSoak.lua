local E, L = unpack(ART)
local CreateFrame = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/KethrezarSoak")
local BossMods = E:GetModule("BossMods")
local MODULE_NAME = "BossMods_KethrezarSoak"
local ENCOUNTER_ID = 3541
local TIMER_KEYS = {[1306631] = true, [1306638] = true}

E:RegisterModuleDefaults(MODULE_NAME, {
    enabled = true,
    position = {point = "CENTER", x = 0, y = 120},
    font = {name = "Friz Quadrata TT", size = 40, outline = "OUTLINE"}
})
local Mod = E:NewModule(MODULE_NAME, "AceEvent-3.0")
BossMods.DisplayTemplates:Register(MODULE_NAME, "position", {
    category = "text", label = L["BossMods_KethrezarSoak"],
    defaultPosition = {point = "CENTER", x = 0, y = 120}
})

function Mod:EnsureDisplay()
    if self.display then return end
    self.display = BossMods.Engines.TextAlert({parent = UIParent, strata = "HIGH", font = self.db.font})
    self.updateFrame = CreateFrame("Frame")
    self.updateFrame:Hide()
    local elapsed = 0
    self.updateFrame:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < 0.05 then return end
        elapsed = 0
        self:UpdateText()
    end)
    BossMods.DisplayTemplates:Place(self, "position", self.display.frame)
end

function Mod:GetAnchor()
    self:EnsureDisplay()
    return self.display.frame
end

function Mod:ReadAssignments()
    self.assignments = {}
    local ids = BossMods.NoteBlock:GetPlayerIdentifiers()
    local current
    for raw in (BossMods.NoteBlock:GetMainNoteText() .. "\n"):gmatch("([^\n]*)\n") do
        local line = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
        line = line:gsub("^%s+", ""):gsub("%s+$", "")
        if line:sub(1, 1) == "#" then
            local tag = line:lower()
            current = tag == "#kethsoak1" and 1 or tag == "#kethsoak2" and 2 or nil
        elseif current and line ~= "" then
            for name in line:gmatch("[^%s,;]+") do
                if BossMods.NoteBlock:IsPlayerToken(name, ids) then
                    self.assignments[current] = true
                end
            end
        end
    end
end
function Mod:UpdateText()
    local now, countdown = GetTime(), nil
    if self.editMode or self.previewMode then
        countdown = 7 - (now - (self.previewStartedAt or now)) % 7
    elseif self.encounterActive then
        for count = 1, 8 do
            local bar = self.bars and self.bars[count]
            if bar then
                local remaining = bar.deadline - now
                if remaining <= -5 then
                    self.bars[count] = nil
                    self.completedCounts[count] = true
                elseif remaining <= 2 and self.assignments[(count - 1) % 2 + 1] then
                    -- Seven continuous seconds: two before bar expiry, five after.
                    local value = remaining + 5
                    countdown = countdown and math.min(countdown, value) or value
                end
            end
        end
    end
    local text = countdown and string.format(L["BossMods_KethrezarSoakCountdown"], math.ceil(countdown)) or ""
    if countdown then self.display:Show() else self.display:Hide() end
    if text ~= self.lastText then self.display:SetText(text); self.lastText = text end
    self.updateFrame:SetShown(self.editMode or self.previewMode or (self.encounterActive and next(self.bars or {}) ~= nil))
end
function Mod:Refresh()
    self:EnsureDisplay()
    self:ReadAssignments()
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
    self.previewStartedAt = GetTime()
    self:Refresh()
end

function Mod:SetPreviewMode(value)
    self.previewMode = value == true
    self.previewStartedAt = GetTime()
    self:Refresh()
end

function Mod:CancelPending()
    self.bars = {}
end

function Mod:Reset()
    self:CancelPending()
    self.lastText = nil
    self.completedCounts = {}
    self.editMode, self.previewMode = false, false
    if self.display then self.display:Hide() end
    if self.updateFrame then self.updateFrame:Hide() end
end

function Mod:OnEncounterStart(_, encounterID)
    self:Reset()
    self.encounterActive = encounterID == ENCOUNTER_ID
    self:ReadAssignments()
end

function Mod:OnEncounterEnd()
    self.encounterActive = false
    self:Reset()
end

function Mod:OnBarTimer(key, text, duration, count, moduleInfo)
    if not self.encounterActive or not TIMER_KEYS[key]
        or not moduleInfo then return end
    count = tonumber(count)
    if not count or count < 1 or count > 8 or count ~= math.floor(count) then return end
    if self.completedCounts[count] then return end
    duration = tonumber(duration)
    if not duration or duration < 0 then return end
    self.bars[count] = {text = text, module = moduleInfo, deadline = GetTime() + duration}
    self:Refresh()
end

function Mod:OnBarStop(text, moduleInfo)
    for count, pending in pairs(self.bars or {}) do
        if pending.text == text and pending.module == moduleInfo
            and GetTime() < pending.deadline then
            self.bars[count] = nil
        end
    end
    if self.display then self:UpdateText() end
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
    self:RegisterMessage("ART_NOTE_CHANGED", "Refresh")
    self:RegisterMessage("ART_NICKNAME_CHANGED", "Refresh")
    self.subscription = BossMods.BigWigs:Subscribe({
        owner = "KethrezarSoak", spellKeys = {1306631, 1306638},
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

E:RegisterBossModFeature("KethrezarSoak", {
    tab = "Worldcore", order = 30, moduleName = MODULE_NAME,
    bossKey = "Kethrezar", bossLabelKey = "BossMods_WC_Boss_Kethrezar", bossOrder = 20,
    labelKey = "BossMods_KethrezarSoak", descKey = "BossMods_KethrezarSoakDesc"
})
