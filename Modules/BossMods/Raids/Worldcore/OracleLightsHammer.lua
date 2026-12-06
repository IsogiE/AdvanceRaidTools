local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_OracleLightsHammer",
    featureKey = "OracleLightsHammer",
    labelKey = "BossMods_OracleLightsHammer",
    descKey = "BossMods_OracleLightsHammerDesc",
    tab = "Worldcore",
    bossKey = "Oracle", bossLabelKey = "BossMods_WC_Boss_Oracle", bossOrder = 60,
    encounterID = 3544, order = 30, defaultEnabled = true,
    mode = "aura", maxDuration = 6, isBossOrRoleAura = false,
    filter = "HARMFUL|!DISPELLABLE",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    timerSpellID = 1317592,
    windowDuration = 6.5, closeAfterWindow = true, cancelOnBarStop = true,
    color = {1, 0.8, 0.1, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
})
