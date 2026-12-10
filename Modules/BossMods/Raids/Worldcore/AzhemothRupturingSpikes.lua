local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_AzhemothRupturingSpikes",
    featureKey = "AzhemothRupturingSpikes",
    labelKey = "BossMods_AzhemothRupturingSpikes",
    descKey = "BossMods_AzhemothRupturingSpikesDesc",
    tab = "Worldcore",
    bossKey = "Azhemoth", bossLabelKey = "BossMods_WC_Boss_Azhemoth", bossOrder = 10,
    encounterID = 3540, order = 20, defaultEnabled = true,
    mode = "aura", isBossOrRoleAura = false,
    filter = "HARMFUL",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    auraSpellIDs = {1310960},
    timerSpellID = 1310958,
    windowDuration = 10, closeAfterWindow = true, cancelOnBarStop = true,
    color = {0.72, 0.35, 0.12, 0.95},
    position = {point = "CENTER", x = 90, y = 0}
})
