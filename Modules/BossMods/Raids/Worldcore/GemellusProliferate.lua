local E, L = unpack(ART)
local CreateFrame = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/GemellusProliferate")
local BossMods = E:GetModule("BossMods")
local MODULE_NAME = "BossMods_GemellusProliferate"
local ENCOUNTER_ID = 3545
local TIMER_KEY = 1318509
local INSTRUCTIONS = {
    ["#gem2big"] = "BossMods_GemellusTwoBig",
    ["#gem1big"] = "BossMods_GemellusOneBig",
    ["#gem0big"] = "BossMods_GemellusZeroBig"
}

E:RegisterModuleDefaults(MODULE_NAME, {
    enabled = true,
    position = {point = "CENTER", x = 0, y = 120},
    font = {name = "Friz Quadrata TT", size = 40, outline = "OUTLINE"}
})
local Mod = E:NewModule(MODULE_NAME, "AceEvent-3.0")
BossMods.DisplayTemplates:Register(MODULE_NAME, "position", {
    category = "text", label = L["BossMods_GemellusProliferate"],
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
    local note = BossMods.NoteBlock:GetMainNoteText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    -- Scan whole tags in reading order, whether on one line or separate lines.
    for tag in note:lower():gmatch("#[%w_]+") do
        if INSTRUCTIONS[tag] then
            self.assignments[#self.assignments + 1] = L[INSTRUCTIONS[tag]]
        end
    end
end

function Mod:UpdateText()
    local lines, now = {}, GetTime()
    if self.editMode or self.previewMode then
        local elapsed = (now - (self.previewStartedAt or now)) % 15
        local remaining = elapsed < 5 and 5 - elapsed or 15 - elapsed
        lines[1] = string.format(L["BossMods_GemellusProliferateCountdown"], L["BossMods_GemellusTwoBig"], math.ceil(remaining))
    elseif self.encounterActive then
        local counts = {}
        for count in pairs(self.bars or {}) do counts[#counts + 1] = count end
        table.sort(counts)
        for _, count in ipairs(counts) do
            local bar = self.bars[count]
            if bar then
                local remaining = bar.deadline - now
                if remaining <= -10 then
                    self.bars[count] = nil
                    self.completedCounts[count] = true
                elseif remaining <= 5 and self.assignments[count] then
                    local countdown = remaining > 0 and remaining or remaining + 10
                    lines[#lines + 1] = string.format(L["BossMods_GemellusProliferateCountdown"],
                        self.assignments[count], math.ceil(countdown))
                end
            end
        end
    end
    if #lines == 0 then self.display:Hide() else self.display:Show() end
    local text = table.concat(lines, "\n")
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
    if not self.encounterActive or key ~= TIMER_KEY
        or not moduleInfo or moduleInfo.moduleName ~= "Gemellus Prime" then return end
    count = tonumber(count)
    if not count or count < 1 or count ~= math.floor(count) then return end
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
    self.subscription = BossMods.BigWigs:Subscribe({
        owner = "GemellusProliferate", spellKeys = {TIMER_KEY},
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

E:RegisterBossModFeature("GemellusProliferate", {
    tab = "Worldcore", order = 30, moduleName = MODULE_NAME,
    bossKey = "GemellusPrime", bossLabelKey = "BossMods_WC_Boss_GemellusPrime", bossOrder = 50,
    labelKey = "BossMods_GemellusProliferate", descKey = "BossMods_GemellusProliferateDesc"
})
