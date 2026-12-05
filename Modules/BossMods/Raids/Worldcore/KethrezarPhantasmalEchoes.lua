local E = unpack(ART)
local CreateFrame, C_Timer = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/KethrezarPhantasmalEchoes")
local BossMods = E:GetModule("BossMods")
local TIMER_KEY = 1307759
local CAST_DELAY = 3 -- Expected cast after the BigWigs bar expires.
local WINDOW_DURATION = 10.5 -- Application allowance plus full aura duration; not a strict admission window.

local Mod = BossMods:RegisterAuraCircleFeature({
    moduleName = "BossMods_KethrezarPhantasmalEchoes",
    featureKey = "KethrezarPhantasmalEchoes",
    labelKey = "BossMods_KethrezarPhantasmalEchoes",
    descKey = "BossMods_KethrezarPhantasmalEchoesDesc",
    tab = "Worldcore",
    bossKey = "Kethrezar", bossLabelKey = "BossMods_WC_Boss_Kethrezar", bossOrder = 20,
    encounterID = 3541, order = 20, defaultEnabled = true,
    mode = "aura", maxDuration = 10, isBossOrRoleAura = false,
    -- Phantasmal Echoes uses duration and source properties.
    -- Use permitted duration/source filters, not restricted spell identities.
    filter = "HARMFUL",
    candidateFilters = {isFromPlayerOrPlayerPet = false},
    color = {1, 0.5, 0, 0.95},
    position = {point = "CENTER", x = 90, y = 0}
})

local ensureDisplay = Mod.EnsureDisplay
function Mod:EnsureDisplay()
    if not self.db.orangeDefaultApplied then
        local color = self.db.color
        if color and color[1] == 0.6 and color[2] == 0.25 and color[3] == 1 then
            self.db.color = {1, 0.5, 0, color[4] or 0.95}
        end
        self.db.orangeDefaultApplied = true
    end
    return ensureDisplay(self)
end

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
        or not moduleInfo then return end
    duration = tonumber(duration)
    if not duration or duration < 0 then return end
    if self.pendingBar then
        self.pendingBar.timer:Cancel()
        self.pendingTimers[self.pendingBar.timer] = nil
    end
    local pending = {text = text, module = moduleInfo, deadline = GetTime() + duration}
    self.pendingBar = pending
    pending.timer = C_Timer.NewTimer(duration + CAST_DELAY, function()
        self.pendingTimers[pending.timer] = nil
        if self.pendingBar ~= pending then return end
        self.pendingBar = nil
        self:OpenWindow()
    end)
    self.pendingTimers[pending.timer] = pending.deadline + CAST_DELAY
end

function Mod:HookBigWigs()
    if self.bigWigsSubscription then return end
    self.bigWigsSubscription = BossMods.BigWigs:Subscribe({
        owner = "KethrezarPhantasmalEchoes", spellKeys = {TIMER_KEY},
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
