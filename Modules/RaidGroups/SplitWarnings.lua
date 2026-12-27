-- ARTSplits sends targeted, short-lived whispers. Bypass Comms' combat
-- queue so an old assignment can never appear when combat ends.
local prefix = "ART_SPLIT_V1"
local frame = CreateFrame("Frame", nil, UIParent)
frame:SetFrameStrata("HIGH")
frame:SetSize(1, 1)
frame:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
frame:Hide()

local label = frame:CreateFontString(nil, "OVERLAY")
label:SetFont(STANDARD_TEXT_FONT, 32, "OUTLINE")
label:SetPoint("CENTER")
label:SetTextColor(1, 0.22, 0.16)

local senderKey, expiry

local function clear()
    frame:Hide()
    senderKey = nil
    if expiry then
        expiry:Cancel()
        expiry = nil
    end
end

local function readable(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "string"
end

local function identity(name, realm)
    if not readable(name) or name == "" then return end
    if not name:find("-", 1, true) then
        if issecretvalue and issecretvalue(realm) then return end
        if not realm or realm == "" then realm = GetNormalizedRealmName() end
        if not readable(realm) or realm == "" then return end
        name = name .. "-" .. realm
    end
    return (strlower(name):gsub("%s+", ""))
end

local function authorized(sender)
    if not sender or not IsInGroup() then return false end
    local raid = IsInRaid()
    local count = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
    for i = 1, count do
        local unit = (raid and "raid" or "party") .. i
        if (UnitIsGroupLeader(unit) or (raid and UnitIsGroupAssistant(unit)))
            and not UnitIsUnit(unit, "player") and identity(UnitFullName(unit)) == sender then
            return true
        end
    end
    return false
end

local function character(full)
    local name, realm = full:match("^([%a\128-\255]+)%-([^%c%s|]+)$")
    if name and #name <= 48 and #realm <= 96 then return name end
end

local localSource = {}
local function show(source, name)
    clear()
    senderKey = source
    label:SetText("You're on the wrong character. Log on " .. name)
    frame:Show()
    expiry = C_Timer.NewTimer(15, clear)
end

-- Local checks never travel through chat or bypass remote sender validation.
function ART.SetLocalSplitWarning(required)
    if senderKey == localSource then clear() end
    if not readable(required) or InCombatLockdown() or
        (IsEncounterInProgress and IsEncounterInProgress()) then return end
    local name = character(required)
    local current = identity(UnitFullName("player"))
    if name and current and current ~= identity(required) then show(localSource, name) end
end

local function receive(channel, payload, distribution, sender)
    if not readable(channel) or channel ~= prefix or not readable(distribution)
        or distribution ~= "WHISPER" or not readable(payload) or #payload > 240 then return end
    local current, required = payload:match("^([^\t]+)\t([^\t]+)$")
    if not current or not character(current) then return end
    local name = character(required)
    if not name or identity(current) ~= identity(UnitFullName("player"))
        or identity(current) == identity(required) then return end
    local source = identity(sender)
    if not authorized(source) then return end
    show(source, name)
end

C_ChatInfo.RegisterAddonMessagePrefix(prefix)
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("ENCOUNTER_START")
frame:RegisterEvent("GROUP_LEFT")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_REGEN_DISABLED" or event == "ENCOUNTER_START"
        or event == "GROUP_LEFT" or event == "PLAYER_ENTERING_WORLD"
        or InCombatLockdown() or (IsEncounterInProgress and IsEncounterInProgress()) then
        if senderKey then clear() end
    elseif event == "GROUP_ROSTER_UPDATE" then
        if senderKey and senderKey ~= localSource and not authorized(senderKey) then clear() end
    elseif event == "CHAT_MSG_ADDON" then
        receive(...)
    end
end)
