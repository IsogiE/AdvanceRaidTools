local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_AzhemothCrystallineSling",
    featureKey = "AzhemothCrystallineSling",
    labelKey = "BossMods_AzhemothCrystallineSling",
    descKey = "BossMods_AzhemothCrystallineSlingDesc",
    tab = "Worldcore",
    bossKey = "Azhemoth", bossLabelKey = "BossMods_WC_Boss_Azhemoth", bossOrder = 10,
    encounterID = 3540, order = 10, defaultEnabled = true,
    mode = "aura", maxDuration = 10, fixedDuration = 8, isBossOrRoleAura = false,
    filter = "HARMFUL",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    timerSpellID = 1308551,
    windowDuration = 9.5, closeAfterWindow = true, cancelOnBarStop = true,
    color = {1, 1, 0, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
})
