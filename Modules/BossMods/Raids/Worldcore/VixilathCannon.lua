local E, L = unpack(ART)
local CreateFrame = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/VixilathCannon")
local BossMods = E:GetModule("BossMods")
local MODULE_NAME = "BossMods_VixilathCannon"
local ENCOUNTER_ID = 3543
local TIMER_KEY = 1308560
local ACTIONS = {
    damage = {name = "Titanshell", button = 1},
    ["break"] = {name = "Realmbreaker", button = 2},
    shield = {name = "Aegisguard", button = 3}
}
local ASSIGNMENT_TAGS = {
    ["#vixmoon"] = true, ["#vixstar"] = true,
    ["#vixordermoon"] = true, ["#vixorderstar"] = true,
    ["#vixshootmoon"] = true, ["#vixshootstar"] = true, ["#vixshoot"] = true
}

E:RegisterModuleDefaults(MODULE_NAME, {
    enabled = true,
    leadTime = 10,
    position = {point = "CENTER", x = 0, y = 120},
    font = {name = "Friz Quadrata TT", size = 40, outline = "OUTLINE"}
})
local Mod = E:NewModule(MODULE_NAME, "AceEvent-3.0")
BossMods.DisplayTemplates:Register(MODULE_NAME, "position", {
    category = "text", label = L["BossMods_VixilathCannon"],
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

function Mod:GetLeadTime()
    return math.max(1, math.min(10, tonumber(self.db.leadTime) or 10))
end

function Mod:ReadAssignments()
    local blocks, current = {}, nil
    for raw in (BossMods.NoteBlock:GetMainNoteText() .. "\n"):gmatch("([^\n]*)\n") do
        local line = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
        line = line:gsub("^%s+", ""):gsub("%s+$", "")
        if line:sub(1, 1) == "#" then
            local tag = line:lower()
            current = ASSIGNMENT_TAGS[tag] and tag or nil
            if current then blocks[current] = {} end
        elseif current and line ~= "" and #blocks[current] < 7 then
            blocks[current][#blocks[current] + 1] = line
        end
    end
    self.assignments = {}
    local ids = BossMods.NoteBlock:GetPlayerIdentifiers()
    for _, side in ipairs({"Moon", "Star"}) do
        local suffix = side:lower()
        local loaders = blocks["#vix" .. suffix] or {}
        local shooters = blocks["#vixshoot" .. suffix] or {}
        if side == "Moon" and not blocks["#vixshootmoon"] then
            shooters = blocks["#vixshoot"] or {}
        end
        for index, order in ipairs(blocks["#vixorder" .. suffix] or {}) do
            local action = ACTIONS[order:lower()]
            local load = loaders[index] and BossMods.NoteBlock:IsPlayerToken(loaders[index], ids)
            local shoot = shooters[index] and BossMods.NoteBlock:IsPlayerToken(shooters[index], ids)
            if action and (load or shoot) then
                self.assignments[index] = self.assignments[index] or {}
                table.insert(self.assignments[index], {side = side, action = action, load = load, shoot = shoot})
            end
        end
    end
end

function Mod:UpdateText()
    local lines, now = {}, GetTime()
    local lead = self:GetLeadTime()
    if self.editMode or self.previewMode then
        lines[1] = string.format(L["BossMods_VixilathCannonCountdown"], "Star", ACTIONS.shield.name, ACTIONS.shield.button, lead)
    elseif self.encounterActive then
        for count = 1, 7 do
            local bar = self.bars and self.bars[count]
            if bar then
                local remaining = bar.deadline - now
                local assignments = self.assignments[count] or {}
                local expiresAt = 2
                for _, assignment in ipairs(assignments) do
                    if assignment.shoot then expiresAt = 5 end
                end
                if remaining <= -expiresAt then
                    self.bars[count] = nil
                    self.completedCounts[count] = true
                elseif remaining <= lead then
                    for _, assignment in ipairs(assignments) do
                        if assignment.load and remaining > -2 then
                            lines[#lines + 1] = string.format(L["BossMods_VixilathCannonCountdown"],
                                assignment.side, assignment.action.name, assignment.action.button,
                                math.max(0, math.ceil(remaining)))
                        end
                        if assignment.shoot and remaining <= 0 then
                            lines[#lines + 1] = string.format(L["BossMods_VixilathCannonShoot"],
                                assignment.side, assignment.action.name)
                        end
                    end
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
    self:Refresh()
end

function Mod:SetPreviewMode(value)
    self.previewMode = value == true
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
        or not moduleInfo or moduleInfo.moduleName ~= "Vixilath" then return end
    count = tonumber(count)
    if not count or count < 1 or count > 7 or count ~= math.floor(count) then return end
    if self.completedCounts[count] then return end
    duration = tonumber(duration)
    if not duration or duration < 0 then return end
    local pending = self.bars[count]
    if pending and GetTime() >= pending.deadline then return end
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
        owner = "VixilathCannon", spellKeys = {TIMER_KEY},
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

E:RegisterBossModFeature("VixilathCannon", {
    tab = "Worldcore", order = 20, moduleName = MODULE_NAME,
    bossKey = "Vixilath", bossLabelKey = "BossMods_WC_Boss_Vixilath", bossOrder = 40,
    labelKey = "BossMods_VixilathCannon", descKey = "BossMods_VixilathCannonDesc"
})
