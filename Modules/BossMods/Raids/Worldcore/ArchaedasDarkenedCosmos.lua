local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_ArchaedasDarkenedCosmos",
    featureKey = "ArchaedasDarkenedCosmos",
    labelKey = "BossMods_ArchaedasDarkenedCosmos",
    descKey = "BossMods_ArchaedasDarkenedCosmosDesc",
    tab = "Worldcore",
    bossKey = "EchoOfArchaedas", bossLabelKey = "BossMods_WC_Boss_EchoOfArchaedas", bossOrder = 70,
    encounterID = 3546, order = 10, defaultEnabled = true,
    mode = "aura", maxDuration = 6, isBossOrRoleAura = false,
    filter = "HARMFUL",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    timerSpellID = 1330345,
    windowDuration = 8.5, closeAfterWindow = true, cancelOnBarStop = true,
    color = {0.6, 0.25, 1, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
})
