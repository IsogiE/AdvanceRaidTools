local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_KethrezarWrithingMadness",
    featureKey = "KethrezarWrithingMadness",
    labelKey = "BossMods_KethrezarWrithingMadness",
    descKey = "BossMods_KethrezarWrithingMadnessDesc",
    tab = "Worldcore",
    bossKey = "Kethrezar", bossLabelKey = "BossMods_WC_Boss_Kethrezar", bossOrder = 20,
    encounterID = 3541, order = 10, defaultEnabled = true,
    mode = "aura", maxDuration = 5, showStacks = true, isBossOrRoleAura = false,
    filter = "HARMFUL|!DISPELLABLE",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    encounterWindow = true,
    color = {0.65, 0.2, 1, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
})
