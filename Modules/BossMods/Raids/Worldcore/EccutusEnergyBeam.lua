local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

local Mod = BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_EccutusEnergyBeam",
    featureKey = "EccutusEnergyBeam",
    labelKey = "BossMods_EccutusEnergyBeam",
    descKey = "BossMods_EccutusEnergyBeamDesc",
    tab = "Worldcore",
    bossKey = "Eccutus", bossLabelKey = "BossMods_WC_Boss_Eccutus", bossOrder = 30,
    encounterID = 3542, order = 20, defaultEnabled = true,
    mode = "aura", maxDuration = 15, showStacks = true, isBossOrRoleAura = false,
    -- Energy Beam (1323845) is a 15-second, non-dispellable debuff.
    -- These permitted filters can also match other short encounter debuffs.
    filter = "HARMFUL|!DISPELLABLE|!CROWD_CONTROL",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    color = {1, 0.45, 0.05, 0.95},
    position = {point = "CENTER", x = 90, y = 0}
})

function Mod:OnChannelStart(_, unit)
    if not self.encounterActive or E:SafeString(unit) ~= "boss1" then return end
    self:EnsureDisplay():SetLiveWindow(true)
end

function Mod:OnChannelStop(_, unit)
    if not self.encounterActive or E:SafeString(unit) ~= "boss1" then return end
    self:StopLiveWindow()
end

local onEnable = Mod.OnEnable
function Mod:OnEnable()
    onEnable(self)
    self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", "OnChannelStart")
    self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", "OnChannelStop")
end
