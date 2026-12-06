local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_VixilathUnstableEnergy",
    featureKey = "VixilathUnstableEnergy",
    labelKey = "BossMods_VixilathUnstableEnergy",
    descKey = "BossMods_VixilathUnstableEnergyDesc",
    tab = "Worldcore",
    bossKey = "Vixilath", bossLabelKey = "BossMods_WC_Boss_Vixilath", bossOrder = 40,
    encounterID = 3543, order = 10, defaultEnabled = true,
    mode = "aura", maxDuration = 6, isBossOrRoleAura = false,
    filter = "HARMFUL|!DISPELLABLE",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    timerSpellID = 1307616,
    windowDuration = 6.5, closeAfterWindow = true, cancelOnBarStop = true,
    color = {0.65, 0.2, 1, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
})
