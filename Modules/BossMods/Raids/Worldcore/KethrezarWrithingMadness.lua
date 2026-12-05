local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

local Mod = BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_KethrezarWrithingMadness",
    featureKey = "KethrezarWrithingMadness",
    labelKey = "BossMods_KethrezarWrithingMadness",
    descKey = "BossMods_KethrezarWrithingMadnessDesc",
    tab = "Worldcore",
    bossKey = "Kethrezar", bossLabelKey = "BossMods_WC_Boss_Kethrezar", bossOrder = 20,
    encounterID = 3541, order = 10, defaultEnabled = true,
    mode = "aura", maxDuration = 5, showStacks = true, isBossOrRoleAura = false,
    -- Writhing Madness: use permitted properties, not spell identity.
    -- maxDuration also excludes permanent auras (duration == 0).
    filter = "HARMFUL|!DISPELLABLE",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    color = {0.65, 0.2, 1, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
})

local onEncounterStart = Mod.OnEncounterStart
function Mod:OnEncounterStart(event, encounterID)
    onEncounterStart(self, event, encounterID)
    if tonumber(encounterID) == self.definition.encounterID then
        self:EnsureDisplay():SetLiveWindow(true)
    end
end
