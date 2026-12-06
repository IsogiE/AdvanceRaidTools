local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_GemellusPsychicSear",
    featureKey = "GemellusPsychicSear",
    labelKey = "BossMods_GemellusPsychicSear",
    descKey = "BossMods_GemellusPsychicSearDesc",
    tab = "Worldcore",
    bossKey = "GemellusPrime", bossLabelKey = "BossMods_WC_Boss_GemellusPrime", bossOrder = 50,
    encounterID = 3545, order = 20, defaultEnabled = true,
    mode = "aura", maxDuration = 6, isBossOrRoleAura = false,
    filter = "HARMFUL|!DISPELLABLE",
    candidateFilters = {isBossAura = true, isFromPlayerOrPlayerPet = false},
    channelUnit = "boss1",
    color = {0.65, 0.2, 1, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
})
