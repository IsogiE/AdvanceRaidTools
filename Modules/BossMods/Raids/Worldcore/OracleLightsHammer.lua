local E = unpack(ART)
local CreateFrame, C_Timer = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/OracleLightsHammer")
local BossMods = E:GetModule("BossMods")
local TIMER_KEY = 1317592
local WINDOW_DURATION = 6.5 -- Allow half a second for application plus six seconds of aura duration.

local Mod = BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_OracleLightsHammer",
    featureKey = "OracleLightsHammer",
    labelKey = "BossMods_OracleLightsHammer",
    descKey = "BossMods_OracleLightsHammerDesc",
    tab = "Worldcore",
    bossKey = "Oracle", bossLabelKey = "BossMods_WC_Boss_Oracle", bossOrder = 60,
    encounterID = 3544, order = 30, defaultEnabled = true,
    mode = "aura", maxDuration = 6, isBossOrRoleAura = false,
    -- Light's Hammer uses duration and dispel properties.
    -- Use permitted duration/dispel filters, not restricted spell identities.
    filter = "HARMFUL|!DISPELLABLE",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    color = {1, 0.8, 0.1, 0.95},
    position = {point = "CENTER", x = 0, y = 0}
})

local cancelPendingTimers = Mod.CancelPendingTimers
function Mod:CancelPendingTimers()
    cancelPendingTimers(self)
    self.pendingBar, self.closeTimer = nil, nil
end

function Mod:OpenWindow()
    if not self.encounterActive then return end
    if self.closeTimer then
        self.closeTimer:Cancel()
        self.pendingTimers[self.closeTimer] = nil
    end
    self:EnsureDisplay():SetLiveWindow(true)
    local timer
    timer = C_Timer.NewTimer(WINDOW_DURATION, function()
        self.pendingTimers[timer] = nil
        self.closeTimer = nil
        self:StopLiveWindow()
    end)
    self.closeTimer = timer
    self.pendingTimers[timer] = GetTime() + WINDOW_DURATION
end

function Mod:OnBarStart(key, text, duration, moduleInfo)
    if not self.encounterActive or key ~= TIMER_KEY
        or not moduleInfo or moduleInfo.moduleName ~= "The Oracle" then return end
    duration = tonumber(duration)
    if not duration or duration < 0 then return end
    if self.pendingBar then
        self.pendingBar.timer:Cancel()
        self.pendingTimers[self.pendingBar.timer] = nil
    end
    local pending = {text = text, module = moduleInfo, deadline = GetTime() + duration}
    self.pendingBar = pending
    pending.timer = C_Timer.NewTimer(duration, function()
        self.pendingTimers[pending.timer] = nil
        if self.pendingBar ~= pending then return end
        self.pendingBar = nil
        self:OpenWindow()
    end)
    self.pendingTimers[pending.timer] = pending.deadline
end

function Mod:HookBigWigs()
    if self.bigWigsSubscription then return end
    self.bigWigsSubscription = BossMods.BigWigs:Subscribe({
        owner = "OracleLightsHammer", spellKeys = {TIMER_KEY},
        onStartBar = function(...) self:OnBarStart(...) end,
        onStopBar = function(text, moduleInfo)
            local pending = self.pendingBar
            if pending and pending.text == text and pending.module == moduleInfo
                and GetTime() < pending.deadline then
                pending.timer:Cancel()
                self.pendingTimers[pending.timer] = nil
                self.pendingBar = nil
            end
        end
    })
end
