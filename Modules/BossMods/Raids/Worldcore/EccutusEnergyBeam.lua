local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_EccutusEnergyBeam",
    featureKey = "EccutusEnergyBeam",
    labelKey = "BossMods_EccutusEnergyBeam",
    descKey = "BossMods_EccutusEnergyBeamDesc",
    tab = "Worldcore",
    bossKey = "Eccutus", bossLabelKey = "BossMods_WC_Boss_Eccutus", bossOrder = 30,
    encounterID = 3542, order = 20, defaultEnabled = true,
    mode = "aura", maxDuration = 15, showStacks = true, isBossOrRoleAura = false,
    filter = "HARMFUL|!DISPELLABLE|!CROWD_CONTROL",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    channelUnit = "boss1", channelCloseDelay = 15.5,
    color = {1, 0.45, 0.05, 0.95},
    position = {point = "CENTER", x = 90, y = 0}
})
