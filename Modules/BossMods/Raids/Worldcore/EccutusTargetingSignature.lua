local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_EccutusTargetingSignature",
    featureKey = "EccutusTargetingSignature",
    labelKey = "BossMods_EccutusTargetingSignature",
    descKey = "BossMods_EccutusTargetingSignatureDesc",
    tab = "Worldcore",
    bossKey = "Eccutus", bossLabelKey = "BossMods_WC_Boss_Eccutus", bossOrder = 30,
    encounterID = 3542, order = 10, defaultEnabled = true,
    mode = "aura", isBossOrRoleAura = false,
    filter = "HARMFUL",
    candidateFilters = {includeDispelTypes = {Magic = true}},
    encounterWindow = true,
    color = {0, 0.75, 0.7, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
})
