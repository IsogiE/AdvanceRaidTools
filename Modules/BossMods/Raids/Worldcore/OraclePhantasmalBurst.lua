local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_OraclePhantasmalBurst",
    featureKey = "OraclePhantasmalBurst",
    labelKey = "BossMods_OraclePhantasmalBurst",
    descKey = "BossMods_OraclePhantasmalBurstDesc",
    tab = "Worldcore",
    bossKey = "Oracle", bossLabelKey = "BossMods_WC_Boss_Oracle", bossOrder = 60,
    encounterID = 3544, order = 60, defaultEnabled = true,
    mode = "aura", maxDuration = 3, showStacks = true, isBossOrRoleAura = false,
    filter = "HARMFUL|!DISPELLABLE|!CROWD_CONTROL",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    encounterWindow = true,
    color = {0.65, 0.2, 1, 0.95},
    position = {point = "CENTER", x = 90, y = 0}
})
