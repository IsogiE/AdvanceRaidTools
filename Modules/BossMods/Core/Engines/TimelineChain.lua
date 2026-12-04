local E = unpack(ART)
local BossMods = E:GetModule("BossMods")
local Engines = BossMods.Engines
local TOLERANCE = 0.2
local BATCH_WINDOW = 0.5

local function isEncounterEvent(info)
    if type(info) ~= "table" then return false end
    if E:IsSecret(info.id) or E:IsSecret(info.duration) or E:IsSecret(info.source) then return false end
    if not info.id or not tonumber(info.duration) then return false end
    local source = info.source
    return source == nil or source == 0 or source == Enum.EncounterTimelineEventSource.Encounter
end

function Engines.TimelineChain(config)
    local recent = {}
    local tracked
    local handle = {}

    local function prune(now)
        for index = #recent, 1, -1 do
            if now - recent[index].time > BATCH_WINDOW then table.remove(recent, index) end
        end
    end

    local function findOpener()
        for _, opener in ipairs(config.getOpeners() or {}) do
            local found, id = 0, nil
            for _, wanted in ipairs(opener.durations) do
                for _, event in ipairs(recent) do
                    if math.abs(event.duration - wanted) <= TOLERANCE then
                        found = found + 1
                        if wanted == opener.track then id = event.id end
                        break
                    end
                end
            end
            if id and found == #opener.durations then return id end
        end
    end

    function handle:Evaluate()
        prune(GetTime())
        local id = findOpener()
        if id then tracked = id end
    end

    function handle:OnAdded(info)
        if not isEncounterEvent(info) then return end
        local now = GetTime()
        prune(now)
        recent[#recent + 1] = {time = now, id = info.id, duration = tonumber(info.duration)}
        local id = findOpener()
        if id then tracked = id end
    end

    function handle:OnStateChanged(eventID)
        if not tracked or E:IsSecret(eventID) or eventID ~= tracked then return end
        local state = C_EncounterTimeline.GetEventState(eventID)
        if E:IsSecret(state) then return end
        if state == Enum.EncounterTimelineEventState.Finished then
            local nextID, count = nil, 0
            prune(GetTime())
            for _, event in ipairs(recent) do
                if event.id ~= eventID then nextID, count = event.id, count + 1 end
            end
            tracked = count == 1 and nextID or nil
            config.onFinished()
        elseif state == Enum.EncounterTimelineEventState.Canceled then
            tracked = nil
        end
    end

    function handle:Reset()
        wipe(recent)
        tracked = nil
    end

    return handle
end
