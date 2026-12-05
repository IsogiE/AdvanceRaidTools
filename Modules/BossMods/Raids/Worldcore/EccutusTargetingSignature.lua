local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

local Mod = BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_EccutusTargetingSignature",
    featureKey = "EccutusTargetingSignature",
    labelKey = "BossMods_EccutusTargetingSignature",
    descKey = "BossMods_EccutusTargetingSignatureDesc",
    tab = "Worldcore",
    bossKey = "Eccutus", bossLabelKey = "BossMods_WC_Boss_Eccutus", bossOrder = 30,
    encounterID = 3542, order = 10, defaultEnabled = true,
    mode = "aura", isBossOrRoleAura = false,
    filter = "HARMFUL",
    -- Targeting Signature: 1321121, 1326794, 1326797, 1326795.
    -- Match Magic debuffs rather than restricted spell identities.
    candidateFilters = {includeDispelTypes = {Magic = true}},
    color = {0, 0.75, 0.7, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
})

local ensureDisplay = Mod.EnsureDisplay
function Mod:EnsureDisplay()
    if not self.db.tealDefaultApplied then
        local color = self.db.color
        if color and color[1] == 1 and color[2] == 0.08 and color[3] == 0.08 then
            self.db.color = {0, 0.75, 0.7, color[4] or 0.95}
        end
        self.db.tealDefaultApplied = true
    end
    return ensureDisplay(self)
end

local onEncounterStart = Mod.OnEncounterStart
function Mod:OnEncounterStart(event, encounterID)
    onEncounterStart(self, event, encounterID)
    if tonumber(encounterID) == self.definition.encounterID then
        self:EnsureDisplay():SetLiveWindow(true)
    end
end
