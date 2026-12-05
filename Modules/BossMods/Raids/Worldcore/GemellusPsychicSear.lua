local E = unpack(ART)
local BossMods = E:GetModule("BossMods")

local Mod = BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_GemellusPsychicSear",
    featureKey = "GemellusPsychicSear",
    labelKey = "BossMods_GemellusPsychicSear",
    descKey = "BossMods_GemellusPsychicSearDesc",
    tab = "Worldcore",
    bossKey = "GemellusPrime", bossLabelKey = "BossMods_WC_Boss_GemellusPrime", bossOrder = 50,
    encounterID = 3545, order = 20, defaultEnabled = true,
    mode = "aura", maxDuration = 6, isBossOrRoleAura = false,
    filter = "HARMFUL|!DISPELLABLE",
    -- Blizzard's boss-aura flag is not an exact caster identity check.
    candidateFilters = {isBossAura = true, isFromPlayerOrPlayerPet = false},
    color = {0.65, 0.2, 1, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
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
