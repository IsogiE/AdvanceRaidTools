local E, L = unpack(ART)

local PROLIFERATE_SPELL_ID = 1318509
local MATRIX_CLEARS_KEY = "matrix_clears"
local ARROWS_ALERT_ID = -3542001
local ARROWS_CASTS = {[4] = true, [5] = true, [6] = true}
local CANNON_ACTIONS = {
    damage = "Titanshell(1)",
    ["break"] = "Realmbreaker(2)",
    shield = "Aegisguard(3)"
}
local PROLIFERATE_TAGS = {
    gem2big = "BossMods_GemellusTwoBig",
    gem1big = "BossMods_GemellusOneBig",
    gem0big = "BossMods_GemellusZeroBig"
}
local WHITE = {1, 1, 1, 1}

local function getReady()
    local bossMods = E:GetModule("BossMods", true)
    return bossMods and bossMods.ReadyAssignments
end

local function getCastNumber(bigWigsText)
    return tonumber(tostring(bigWigsText or ""):match("(%d+)%D*$"))
end

local function getSectionLines(ctx, tag)
    local sections = ctx.tags and ctx.tags[tag]
    return sections and sections[1] and sections[1].lines or {}
end

local function getCannonState(castNumber)
    local ready = getReady()
    if not ready or not castNumber then
        return nil
    end

    local ctx = ready:BuildContext()
    for _, side in ipairs({"Moon", "Star"}) do
        local key = side:lower()
        local loader = getSectionLines(ctx, "vix" .. key)[castNumber]
        local shooter = getSectionLines(ctx, "vixshoot" .. key)[castNumber]
        local order = getSectionLines(ctx, "vixorder" .. key)[castNumber]
        local action = order and CANNON_ACTIONS[ready:CleanToken(order):lower()]
        local textKey = action and (
            (loader and ready:FindPlayerInText(loader, ctx) and "BossMods_VixilathCannonText")
            or (shooter and ready:FindPlayerInText(shooter, ctx) and "BossMods_VixilathCannonShootText")
        )
        if textKey then
            return {
                castNumber = castNumber,
                message = L[textKey]:format(side, action),
                color = WHITE
            }
        end
    end
end

local function getKethrezarSoakState(castNumber)
    local ready = getReady()
    if not ready or not castNumber then
        return nil
    end

    local tag = castNumber % 2 == 1 and "KethSoak1" or "KethSoak2"
    if not ready:FindPlayerInHashTag(ready:BuildContext(), tag, {hashtagMultiline = true}) then
        return nil
    end

    return {castNumber = castNumber, message = L["BossMods_KethrezarSoakText"], color = WHITE}
end

local function getProliferateState(castNumber)
    local ready = getReady()
    if not ready or not castNumber then
        return nil
    end

    local count = 0
    for _, word in ipairs(ready:Words(ready:GetMainNoteText())) do
        local key = word:sub(1, 1) == "#" and PROLIFERATE_TAGS[ready:NormalizeTag(word)]
        if key then
            count = count + 1
            if count == castNumber then
                return {castNumber = castNumber, message = L[key], color = WHITE}
            end
        end
    end
end

local function getAssignmentTextState(self, ability, testMode, bigWigsText)
    local assignmentType = ability and ability.assignmentType

    if assignmentType == "vixilathCannon" then
        if testMode then
            return {message = L["BossMods_VixilathCannonText"]:format("Star", CANNON_ACTIONS.shield), color = WHITE}
        end
        return getCannonState(getCastNumber(bigWigsText))
    elseif assignmentType == "kethrezarSoak" then
        if testMode then
            return {message = L["BossMods_KethrezarSoakText"], color = WHITE}
        end
        return getKethrezarSoakState(getCastNumber(bigWigsText))
    elseif assignmentType == "gemellusProliferate" then
        if testMode then
            return {message = L["BossMods_GemellusTwoBig"], color = WHITE}
        end
        return getProliferateState(self.worldcoreProliferateCast)
    end
end

local function getAssignmentPreviewState(ability)
    return getAssignmentTextState(nil, ability, true)
end

local function onBigWigsStartBar(self, spellID, bigWigsText, duration, _, spellKey)
    if spellID == 1326343 and self.worldcorePhase then
        -- Mind Crush can already supply the 7.8s soak countdown.
        local settings = self:GetAbilitySettings(spellID)
        local key = self.worldcorePhase.mythic and "mythic" or "heroic"
        if settings and settings.difficulties[key] and settings.bar and settings.bar.enabled then
            self.worldcorePhase.soakImpact = GetTime() + duration + 7.8
            self.worldcorePhase.soakToken = self:CreateCustomTriggerToken()
        end
    elseif spellID == PROLIFERATE_SPELL_ID then
        local endsAt = GetTime() + (tonumber(duration) or 0)
        local last = self.worldcoreProliferateEndsAt
        if not last or math.abs(endsAt - last) > 5 then
            self.worldcoreProliferateCast = (self.worldcoreProliferateCast or 0) + 1
        end
        self.worldcoreProliferateEndsAt = endsAt
    elseif spellKey == MATRIX_CLEARS_KEY then
        local castNumber = getCastNumber(bigWigsText)
        local arrows = self:GetAbility(ARROWS_ALERT_ID)
        self.worldcoreArrowsStarted = self.worldcoreArrowsStarted or {}
        if arrows and ARROWS_CASTS[castNumber] and not self.worldcoreArrowsStarted[castNumber] then
            self.worldcoreArrowsStarted[castNumber] = true
            self:StartFollowupBar(arrows, duration, false)
        end
    end
end

local function onEncounterStart(self, ...)
    self.worldcoreProliferateCast = nil
    self.worldcoreProliferateEndsAt = nil
    self.worldcoreArrowsStarted = nil
    E.WorldcoreReminders.Start(self, ...)
end

E:CreateAbilityAlertsModule({
    moduleName = "BossMods_WorldcoreAbilityAlerts",
    featurePrefix = "Worldcore",
    getAbilityData = function()
        return E.WorldcoreAbilityData or {}
    end,
    presetVersionField = "worldcoreBarPresetVersion",
    extraSpellKeys = {MATRIX_CLEARS_KEY},
    onBigWigsStartBar = onBigWigsStartBar,
    onEncounterStart = onEncounterStart,
    resetEncounterTracking = E.WorldcoreReminders.Reset,
    preserveOnStage = function(self)
        return self.worldcorePhase and self.worldcorePhase.active
    end,
    events = E.WorldcoreReminders.events,
    getAssignmentTextState = getAssignmentTextState,
    getAssignmentPreviewState = getAssignmentPreviewState
})
