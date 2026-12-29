local E = unpack(ART)
local _, C_Timer = E:DiagnosticBindings("Modules/BossMods/Raids/Worldcore/Reminders")
local reminders = {}
E.WorldcoreReminders = reminders

-- Negative IDs keep these phase-driven reminders independent of provider bars.
local definitions = {
    [3540] = {
        {1311501, "Brilliant Ascent", "Adds", 6},
        {1308609, "Crystalline Tremor", "AoE", 6},
        {1311557, "Shattering Descent", "Get Safe", 4.6, "FF4444"}
    },
    [3541] = {
        {1306935, "Abyssal Crush", "Slam", 4},
        {1309589, "Abyssal Assault", "P2 Slam", 6},
        {1308484, "Phantasmal Oblivion", "Lines", 10},
        {1308109, "Phantasmal Oblivion (target)", "Targeted", 10, "FF4444"}
    },
    [3542] = {{1331867, "Stellar Reordering", "Soak", 6.1, "00FFC3"}},
    [3545] = {
        {1315895, "Astral Cinders", "Dispels", 8, "00CCFF"},
        {1325658, "Silent Oblivion", "Interrupt Adds", 8}
    },
    [3544] = {
        {1326654, "Fixate", "Fixate Adds", 8},
        {1320608, "Waves of Agony", "Dodge", 4, "FF4444"},
        {1321231, "Loneliness Manifest", "Healer Adds", 8, "00FFC3"},
        {1319578, "Desolation Beam", "Beam", 8},
        {1319371, "Mindshatter Assault", "Soak", 7.8, "A335EE"}
    },
    [3546] = {
        {1323561, "Corrupted Mass", "Soaks", 8, "00FFC3"},
        {1325258, "Dark Lightning", "Debuffs", 8},
        {1336589, "Eclipsed Lattice", "Transition Puzzle", 6},
        {1326117, "Corrupted Custodian", "Custodian Adds", 4}
    }
}

function reminders.AddAbilities(boss)
    for index, row in ipairs(definitions[boss.encounterID] or {}) do
        table.insert(boss.abilities, {
            spellID = -row[1], settingsKey = row[2], name = row[2], shortName = row[3],
            kind = "followupBar", mechanic = {duration = row[4]},
            defaultBarEnabled = true, defaultBarColor = row[5] or "FFCC1A",
            defaultTextEnabled = false, defaultTextSecondsBefore = row[4], order = 100 + index
        })
    end
end

local function stopPhase(mod)
    local state = mod.worldcorePhase
    if not state then return end
    mod.worldcorePhase = nil
    for timer in pairs(state.timers) do timer:Cancel() end
    for id in pairs(state.active) do
        mod:InvalidateAbility(id)
        local bar = mod.bars[id]
        if bar then bar:Stop(); bar:Hide() end
    end
end
reminders.Reset = stopPhase

local function show(mod, state, spell, impact)
    local id = -spell
    local ability = mod:GetAbility(id)
    local remaining = impact - GetTime()
    if remaining <= 0 or not ability or not mod:IsAbilityFeatureEnabled(ability) then return end
    local settings = mod:GetAbilitySettings(id)
    if not settings or not settings.difficulties[state.mythic and "mythic" or "heroic"] then return end
    state.active[id] = true
    local token = mod:InvalidateAbility(id)
    local direction = state.directions[impact]
    if direction then
        ability = setmetatable({shortName = "Slam " .. direction}, {__index = ability})
    end
    local covered = spell == 1319371 and state.soakImpact and math.abs(state.soakImpact - impact) < 1
        and mod:IsTokenValid(1326343, state.soakToken)
    if settings.bar and settings.bar.enabled and not covered then
        mod:StartBar(ability, settings.bar, remaining)
    end
    -- A late personal warning must still finish at the mechanic's impact.
    if settings.text and settings.text.enabled and (settings.text.secondsBefore or 7) > remaining then
        settings = {bar = settings.bar, audio = settings.audio,
            text = setmetatable({secondsBefore = remaining}, {__index = settings.text})}
    end
    mod:ScheduleMechanicTextAndAudio(ability, settings, token, remaining)
end

local function queue(mod, state, spell, times, origin)
    local ability = mod:GetAbility(-spell)
    if not ability then return end
    local lead = ability.mechanic.duration
    for i, offset in ipairs(times) do
        local impact = (origin or state.start) + offset
        -- ART has one bar per ability. Keep the current countdown until impact.
        local start = impact - lead
        if i > 1 then start = math.max(start, (origin or state.start) + times[i-1]) end
        if impact > GetTime() then
            local function fire()
                if mod.worldcorePhase == state then show(mod, state, spell, impact) end
            end
            local delay = start - GetTime()
            if delay <= 0 then
                fire()
            else
                local timer
                timer = C_Timer.NewTimer(delay, function()
                    state.timers[timer] = nil
                    fire()
                end)
                state.timers[timer] = true
            end
        end
    end
end

local function series(first, step, count)
    local times = {}
    for i = 1, count do times[i] = first + (i-1) * step end
    return times
end

local function phase(mod, encounter, mythic, number, start, pull)
    stopPhase(mod)
    local s = {encounter = encounter, mythic = mythic, number = number, start = start,
        pull = pull or start, active = {}, timers = {}, directions = {}}
    mod.worldcorePhase = s
    if encounter == 3544 then mod:SendMessage("ART_WORLDCORE_STAGE", encounter, number) end
    local function add(spell, times) queue(mod, s, spell, times) end
    local healer = E:GetPlayerRole() == "HEALER"
    if encounter == 3540 then
        add(1308609, mythic and {29.6,63.6,97.6} or {26.6,58.6,90.6})
        add(1311501, {mythic and 133 or 109})
    elseif encounter == 3541 then
        if number == 1 then
            s.slams = mythic and {
                21.5,24.5,29.2,32.2,37,40,61.9,64.9,69.6,72.6,77.4,80.4,
                121.8,124.8,129.5,132.5,137.3,140.3,162.1,165.1,169.9,172.9,177.6,180.7
            } or {21.5,26.2,31,35.7,61.5,66.2,71,75.7,121.5,126.2,131,135.7,161.5,166.2,171,175.7}
            s.lines = mythic and {96.6,196.8} or {101,201}
        else
            s.slams = mythic and series(14.5,7,13) or {14.5,28.6,35.5,49.7,56.5,70.7,77.5,91.7,98.5,112.7,119.5}
            s.lines = mythic and {20.7,54.7,83.9} or {}
        end
        s.slamSpell = number == 1 and 1306935 or 1309589
        add(s.slamSpell, s.slams)
        add(1308484, s.lines)
    elseif encounter == 3542 then
        add(1331867, ({
            {36.7,50.1,66.7,80.1,94.7}, {36.1,50.1,66.1,80.1,94.1}, {38.1,50.1,68.1,80.1,96.1}
        })[number])
    elseif encounter == 3545 then
        s.transition = (mythic and {90,191.3,292.5} or {90,192.3,294.5})[number]
        if number == 1 then
            add(1325658, {mythic and 32.6 or 32.8})
            if healer then add(1315895, mythic and {11.9,33.8,55.1,80.6} or {12,33.8,54.6,81.3}) end
        elseif number < 4 then
            add(1325658, {mythic and 32.5 or 32.7})
            if healer then add(1315895, mythic and {12.2,34.2,55.1} or {12.4,34,54.7}) end
        else
            add(1325658, mythic and {32.8,93.5} or {32.7,93,154.1})
            if healer then add(1315895, mythic and {11.9,34.2,54.9,81.6,102.7,123.3}
                or {12.9,34,54.7,82.6,103.3,124,144.6,165.3}) end
        end
    elseif encounter == 3544 then
        if number == 1 then
            add(1326654, mythic and {36,86} or {48,108})
        elseif number == 1.6 then
            add(1320608, series(12,4,14))
            if healer then add(1321231, {10,30,50}) end
        elseif number == 2 then
            add(1319578, series(9.6,70,4))
            add(1326654, {68})
            add(1319371, series(41.8,70,4))
        end
    elseif encounter == 3546 then
        if number == 1 then
            if mythic then add(1336589, {211}) else add(1326117, series(213.3,8,4)) end
            add(1325258, series(216,10,mythic and 13 or 3))
        else
            add(1323561, series(mythic and 21 or 24.5,30,6))
        end
    end
end

function reminders.Start(mod, encounter, _, difficulty)
    if not definitions[encounter] or (difficulty ~= 15 and difficulty ~= 16) then return end
    if encounter == 3542 and difficulty ~= 16 then return end
    phase(mod, encounter, difficulty == 16, 1, GetTime())
end

local function advance(mod, s, number, start)
    phase(mod, s.encounter, s.mythic, number, start, s.pull)
end

-- Timeline events queued together mark a phase boundary. Measure from the first event.
local function timeline(mod, s, info, now)
    if not info or E:IsSecret(info.duration) or E:IsSecret(info.id) or E:IsSecret(info.source)
        or not info.duration or (info.source and info.source ~= 0 and info.source ~= Enum.EncounterTimelineEventSource.Encounter) then return end
    local d, boss, n = info.duration, s.encounter, s.number
    if boss == 3541 then
        if n == 1 and d == 8 then advance(mod, s, 2, now) end
        return
    elseif boss == 3545 then
        if not s.transition then return end
        local elapsed = now - s.pull
        if d == 20 and math.abs(elapsed - s.transition + 19) < 2.5 then
            s.eventID = info.id
        elseif d == 18 and (s.split or elapsed >= s.transition) then
            advance(mod, s, n+1, now)
        elseif d == 33 and s.split and now - s.split > 9 then
            advance(mod, s, n+1, now-4.8)
        elseif d == 6 and not s.split and elapsed >= s.transition then
            s.split = now - (s.mythic and 10.5 or 11.5)
        end
        return
    elseif boss == 3540 and d == 15 and info.source == Enum.EncounterTimelineEventSource.Encounter then
        s.air = true
        s.seen = s.seen or UnitExists("boss2")
    elseif boss == 3546 and n == 1 and s.mythic and d == 210 and now - s.start < 10 then
        s.eventID = info.id
    end
    if now - (s.landing or s.start) < 10 then return end
    if not s.batch or now - s.batch.time > 0.3 then s.batch = {time = now, count = 0} end
    local batch = s.batch
    batch.count = batch.count + 1
    batch[d] = true
    if boss == 3540 and s.landing and batch.count >= 5 and batch[s.mythic and 120 or 96] then
        advance(mod, s, n, batch.time)
    elseif boss == 3542 and n < 3 and batch.count >= 5 and batch[98] then
        advance(mod, s, n+1, batch.time)
    elseif boss == 3544 then
        if n == 1 and batch[64] and batch[18] and batch[5] and batch[13] then
            advance(mod, s, 1.5, batch.time)
        elseif n == 1.5 and batch[64] and batch[10] and batch[4] then
            advance(mod, s, 1.6, batch.time)
        end
    elseif boss == 3546 and n == 1 then
        if (s.mythic and batch[30.5] and batch[16] and batch[22])
            or (not s.mythic and batch.count >= 3 and batch[32.5]) then
            advance(mod, s, 2, batch.time)
        end
    end
end

local function direction(mod, s, event, now)
    -- The raid macro calls left and the yell macro calls right. Chat text can be secret.
    local side = event == "CHAT_MSG_YELL" and "Right" or "Left"
    for i, offset in ipairs(s.slams) do
        local impact = s.start + offset
        if impact > now then
            if impact - now > (s.number == 1 and 4 or 6) or s.directions[impact] then return end
            if s.mythic and s.number == 1 then
                if i % 2 == 0 then return end
                s.directions[s.start + s.slams[i+1]] = side == "Left" and "Right" or "Left"
            end
            s.directions[impact] = side
            show(mod, s, s.slamSpell, impact)
            return
        end
    end
end

local function warnDescent(mod, s)
    -- The add disappearing signals danger, but only the boss cast anchors the impact.
    local id = -1311557
    local ability = mod:GetAbility(id)
    local settings = mod:GetAbilitySettings(id)
    if not ability or not mod:IsAbilityFeatureEnabled(ability) or not settings
        or not settings.difficulties[s.mythic and "mythic" or "heroic"]
        or not (settings.bar.enabled or settings.text.enabled) then return end
    s.active[id] = true
    local token = mod:InvalidateAbility(id)
    mod:ShowText(ability, {message = "{spell}"}, 0, token)
    mod:Schedule(id, 12, token, function() mod:InvalidateAbility(id) end)
end

local function handle(mod, event, value)
    local s = mod.worldcorePhase
    if not s then return end
    local now = GetTime()
    if event == "PLAYER_LEAVING_WORLD" then
        stopPhase(mod)
    elseif event == "ENCOUNTER_TIMELINE_EVENT_ADDED" then
        timeline(mod, s, value, now)
    elseif event == "ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED" then
        if not s.eventID or E:IsSecret(value) or value ~= s.eventID then return end
        local status = C_EncounterTimeline.GetEventState(value)
        if not E:IsSecret(status) and status == Enum.EncounterTimelineEventState.Canceled then
            s.eventID = nil
            if s.encounter == 3546 then s.watchAdds = true
            elseif s.transition and now - s.pull >= s.transition - 3 then s.split = now end
        end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if s.watchAdds and now - s.start >= 211 and not UnitExists("boss2") and UnitCanAttack("player", value) then
            s.watchAdds = nil
            queue(mod, s, 1326117, {8,16}, now)
        end
    elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" and s.air then
        if UnitExists("boss2") then
            s.seen = true
        elseif s.seen and UnitExists("boss1") then
            s.air, s.seen, s.descent = nil, nil, true
            warnDescent(mod, s)
        end
    elseif event == "ENCOUNTER_WARNING" then
        if not value or E:IsSecret(value.duration) or E:IsSecret(value.severity)
            or value.severity ~= Enum.EncounterEventSeverity.Medium then return end
        if s.descent and value.duration == 3.5 then
            s.warning = now
        elseif s.lines and value.duration == 10 then
            for _, offset in ipairs(s.lines) do
                local impact = s.start + offset
                if impact > now and impact - now <= 11.5 and s.target ~= impact then
                    s.target = impact
                    show(mod, s, 1308109, impact)
                    break
                end
            end
        end
    elseif event == "UNIT_SPELLCAST_START" then
        if E:IsSecret(value) or value ~= "boss1" then return end
        if s.encounter == 3544 and s.number == 1.6 then
            advance(mod, s, 2, now)
        elseif s.warning and now - s.warning <= 2 and s.number < 3 then
            advance(mod, s, s.number+1, now + (s.mythic and 19 or 20))
            mod.worldcorePhase.landing = now
            show(mod, mod.worldcorePhase, 1311557, now + 4.6)
        end
    elseif s.slams and (event == "CHAT_MSG_RAID" or event == "CHAT_MSG_RAID_LEADER" or event == "CHAT_MSG_YELL") then
        if not E:IsSecret(value) then
            local expected = event == "CHAT_MSG_YELL" and "right" or "left"
            if type(value) ~= "string" or value:lower() ~= expected then return end
        end
        direction(mod, s, event, now)
    end
end

reminders.events = {
    ENCOUNTER_TIMELINE_EVENT_ADDED = handle, ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED = handle,
    ENCOUNTER_WARNING = handle, INSTANCE_ENCOUNTER_ENGAGE_UNIT = handle,
    UNIT_SPELLCAST_START = handle, NAME_PLATE_UNIT_ADDED = handle, PLAYER_LEAVING_WORLD = handle,
    CHAT_MSG_RAID = handle, CHAT_MSG_RAID_LEADER = handle, CHAT_MSG_YELL = handle
}
