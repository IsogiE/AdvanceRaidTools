local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_KethrezarPhantasmalEchoes",
    featureKey = "KethrezarPhantasmalEchoes",
    labelKey = "BossMods_KethrezarPhantasmalEchoes",
    descKey = "BossMods_KethrezarPhantasmalEchoesDesc",
    tab = "Worldcore",
    bossKey = "Kethrezar", bossLabelKey = "BossMods_WC_Boss_Kethrezar", bossOrder = 20,
    encounterID = 3541, order = 20, defaultEnabled = true,
    mode = "aura", maxDuration = 10, isBossOrRoleAura = false,
    filter = "HARMFUL",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    timerSpellID = 1307759, altTimerSpellID = 1308191,
    triggerOffset = 3,
    windowDuration = 10.5, closeAfterWindow = true, cancelOnBarStop = true,
    color = {1, 0.5, 0, 0.95},
    position = {point = "CENTER", x = 90, y = 0}
})
