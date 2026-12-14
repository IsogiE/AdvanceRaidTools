local E, L = unpack(ART)
local CreateFrame, C_Timer, hooksecurefunc = E:DiagnosticBindings("AdvanceRaidTools_Options/Modules/RaidGroups/RaidGroupsEditor")
local T = E.Templates

local RaidGroups = E:GetModule("RaidGroups", true)
if not RaidGroups then
    return
end

ART.RaidGroupsEditor = RaidGroups

local strtrim = strtrim
local strmatch = string.match
local strgmatch = string.gmatch
local strformat = string.format
local tinsert = table.insert
local tconcat = table.concat

-- Read the shared constants 
local GROUP_COUNT = RaidGroups.GROUP_COUNT
local SLOTS_PER_GROUP = RaidGroups.SLOTS_PER_GROUP
local SLOT_W = RaidGroups.SLOT_W
local SLOT_H = RaidGroups.SLOT_H
local SLOT_GAP = RaidGroups.SLOT_GAP
local NAME_ROW_H = RaidGroups.NAME_ROW_H
local EDITOR_W = RaidGroups.EDITOR_W
local EDITOR_H = RaidGroups.EDITOR_H
local classColor = RaidGroups.classColor
local colorize = RaidGroups.colorize
local stripColor = RaidGroups.stripColor

-- Editor-only
local function cursorOver(frame, mx, my)
    if not frame or not frame:IsShown() then
        return false
    end
    local l, r, t, b = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
    if not (l and r and t and b) then
        return false
    end
    mx = mx or (select(1, GetCursorPosition()) / frame:GetEffectiveScale())
    my = my or (select(2, GetCursorPosition()) / frame:GetEffectiveScale())
    return mx >= l and mx <= r and my >= b and my <= t
end

local function ensureDragContainer(self)
    if self._dragContainer then
        return self._dragContainer
    end
    local c = CreateFrame("Frame", nil, UIParent)
    c:SetAllPoints(UIParent)
    c:SetFrameStrata("TOOLTIP")
    self._dragContainer = c
    return c
end

local function getDragPreview(self)
    if self._dragPreview then
        return self._dragPreview
    end
    local parent = ensureDragContainer(self)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetSize(SLOT_W, SLOT_H)
    E:SetTemplate(f, "Default")
    E:SetSolidBackdrop(f)
    -- Keep the accent-colored border during drag; opt out of the auto reskin
    f.artSkipAutoBorder = true
    f:SetBackdropBorderColor(unpack(E.media.valueColor))
    f:SetFrameStrata("TOOLTIP")
    f.text = E:CreateFontString(f, nil, "OVERLAY")
    f.text:SetPoint("CENTER")
    f:EnableMouse(false)
    f:Hide()
    self._dragPreview = f
    return f
end

local function startDragPreview(self, text, r, g, b)
    local p = getDragPreview(self)
    p.text:SetText(text or "")
    p.text:SetTextColor(r or 1, g or 1, b or 1)
    p:ClearAllPoints()
    p:SetScript("OnUpdate", function(frame)
        local scale = UIParent:GetEffectiveScale()
        local cx, cy = GetCursorPosition()
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / scale, cy / scale)
    end)
    p:Show()
end

local function stopDragPreview(self)
    if self._dragPreview then
        self._dragPreview:SetScript("OnUpdate", nil)
        self._dragPreview:Hide()
    end
end

local function setNameRowHover(row, hovered)
    row:SetBackdropBorderColor(unpack(hovered and E.media.valueColor or E.media.borderColor))
end

local function resetNameRowVisual(row)
    row:SetAlpha(1)
    setNameRowHover(row, row:IsMouseOver() and not row._dragging)
end

local function clearAllEditFocus(editor)
    local focus = GetCurrentKeyBoardFocus()
    if focus and focus.ClearFocus then
        focus:ClearFocus()
    end
    if editor._slots then
        for _, group in ipairs(editor._slots) do
            for _, eb in ipairs(group) do
                eb:ClearFocus()
            end
        end
    end
end

local function setSlotValue(self, eb, name, aliases, nicknameAliases)
    name = name and strtrim(name) or ""
    if name == "" then
        eb:SetText("")
        eb.usedName = nil
        eb.assignmentName = nil
        return
    end
    if not aliases or not nicknameAliases then
        aliases, nicknameAliases = select(5, self:BuildRaidRosterMaps())
    end
    local identity = self:GetAssignmentIdentity(name, aliases, nicknameAliases)
    local resolvedName = self:ResolveRosterAssignmentName(identity, aliases, nicknameAliases)
    local className = resolvedName or E:NormalizeName(name)
    local class = E:GetClassByName(className)
    local r, g, b = classColor(class)
    local display = self:GetAssignmentDisplayName(identity)
    eb:SetText(colorize(display, r, g, b))
    eb:SetCursorPosition(0)
    eb.assignmentName = identity -- stable person identity used by presets/apply
    eb.usedName = resolvedName or className -- live character used for color/list state
end

local function refreshSlotBindings(self)
    if not self._slots then
        return
    end
    local aliases, nicknameAliases = select(5, self:BuildRaidRosterMaps())
    for _, group in ipairs(self._slots) do
        for _, eb in ipairs(group) do
            local identity = eb.assignmentName or eb.usedName
            if identity and identity ~= "" then
                setSlotValue(self, eb, identity, aliases, nicknameAliases)
            end
        end
    end
end

function RaidGroups:FindSlotUnderCursor()
    if not self._editor or not self._slots then
        return nil
    end
    local scale = self._editor:GetEffectiveScale()
    local mx, my = GetCursorPosition()
    mx, my = mx / scale, my / scale
    for _, group in ipairs(self._slots) do
        for _, eb in ipairs(group) do
            local container = eb._container
            if container and cursorOver(container, mx, my) then
                return eb
            end
        end
    end
end

local sharedSlotEditBox

local function applyEditBoxFont(eb)
    local size = (E.media.normFontSize or 12) - 2
    local outline = E.media.normFontOutline or "OUTLINE"
    if outline == "NONE" then
        outline = ""
    end
    eb:SetFont(E.media.normFont, size, outline)
end

local function getSharedSlotEditBox()
    if sharedSlotEditBox then
        return sharedSlotEditBox
    end

    local eb = CreateFrame("EditBox", nil, UIParent)
    eb:SetAutoFocus(false)
    applyEditBoxFont(eb)
    eb:SetJustifyH("LEFT")
    eb:SetMaxLetters(24)
    eb:Hide()

    eb:SetScript("OnEscapePressed", function(self_)
        self_:ClearFocus()
    end)
    eb:SetScript("OnEnterPressed", function(self_)
        self_:ClearFocus()
    end)
    eb:SetScript("OnTextChanged", function(self_, userInput)
        if userInput then
            self_:SetTextColor(1, 1, 1)
        end
    end)

    eb:SetScript("OnEditFocusLost", function(self_)
        local slot = self_._activeSlot
        local originalIdentity = self_._originalIdentity
        local originalText = self_._originalText
        self_._activeSlot = nil
        self_._originalIdentity = nil
        self_._originalText = nil
        self_:Hide()
        if slot and slot._label then
            slot._label:Show()
        end
        if slot then
            local plain = strtrim(self_:GetText() or "")
            if plain == "" then
                slot._label:SetText("")
                slot.usedName = nil
                slot.assignmentName = nil
            else
                setSlotValue(RaidGroups, slot,
                    originalIdentity and plain == originalText and originalIdentity or plain)
            end
            RaidGroups:PopulateNameList()
            RaidGroups:UpdateSlotTints()
        end
    end)

    sharedSlotEditBox = eb
    return eb
end

local function activateSlotEdit(slot)
    local eb = getSharedSlotEditBox()

    -- Commit any pending edit on a different slot first
    if eb._activeSlot and eb._activeSlot ~= slot then
        eb:ClearFocus()
    end

    eb:ClearAllPoints()
    eb:SetParent(slot)
    eb:SetPoint("TOPLEFT", slot, "TOPLEFT", 4, -2)
    eb:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -4, 2)
    eb:SetFrameLevel(slot:GetFrameLevel() + 5)
    eb._activeSlot = slot

    if slot._label then
        slot._label:Hide()
    end

    local identity = slot.assignmentName or slot.usedName
    if identity and identity ~= "" then
        local class = E:GetClassByName(slot.usedName)
        local r, g, b = classColor(class)
        eb:SetTextColor(r, g, b)
        local display = RaidGroups:GetAssignmentDisplayName(identity) or identity
        eb:SetText(display)
        eb._originalIdentity = identity
        eb._originalText = display
    else
        eb:SetTextColor(1, 1, 1)
        eb:SetText("")
        eb._originalIdentity = nil
        eb._originalText = ""
    end
    eb:Show()
    eb:SetFocus()
end

local function createSlotEditBox(self, parent, group, slot)
    local container = CreateFrame("Button", nil, parent, "BackdropTemplate")
    container:SetSize(SLOT_W, SLOT_H)
    E:SetTemplate(container, "Default")
    container:RegisterForClicks("LeftButtonUp")

    local label = E:CreateFontString(container, nil, "OVERLAY", (E.media.normFontSize or 12) - 2)
    label:SetPoint("TOPLEFT", 4, -2)
    label:SetPoint("BOTTOMRIGHT", -4, 2)
    label:SetJustifyH("LEFT")
    container._label = label

    container._container = container
    container._group = group
    container._slot = slot
    container.usedName = nil
    container.assignmentName = nil

    function container:SetText(text)
        self._label:SetText(text or "")
    end
    function container:GetText()
        return self._label:GetText() or ""
    end
    function container:SetCursorPosition()
    end
    function container:ClearFocus()
        if sharedSlotEditBox and sharedSlotEditBox._activeSlot == self then
            sharedSlotEditBox:ClearFocus()
        end
    end
    function container:HasFocus()
        return sharedSlotEditBox and sharedSlotEditBox._activeSlot == self and sharedSlotEditBox:HasFocus() or false
    end

    container:SetScript("OnClick", function(self_)
        activateSlotEdit(self_)
    end)

    -- Drag handling
    container:RegisterForDrag("LeftButton")
    container:SetScript("OnDragStart", function(self_)
        local identity = self_.assignmentName or self_.usedName
        if not identity or identity == "" then
            return
        end
        clearAllEditFocus(RaidGroups._editor)
        local class = E:GetClassByName(self_.usedName)
        local r, g, b = classColor(class)
        self_._dragging = true
        startDragPreview(RaidGroups, RaidGroups:GetAssignmentDisplayName(identity), r, g, b)
    end)

    container:SetScript("OnDragStop", function(self_)
        if not self_._dragging then
            return
        end
        self_._dragging = nil
        stopDragPreview(RaidGroups)

        local srcName = self_.assignmentName or self_.usedName
        if not srcName then
            return
        end

        local target = RaidGroups:FindSlotUnderCursor()
        if target and target ~= self_ then
            local targetName = target.assignmentName or target.usedName
            if targetName and targetName ~= "" then
                setSlotValue(RaidGroups, self_, targetName)
                setSlotValue(RaidGroups, target, srcName)
            else
                setSlotValue(RaidGroups, target, srcName)
                setSlotValue(RaidGroups, self_, "")
            end
        elseif RaidGroups._nameListFrame and cursorOver(RaidGroups._nameListFrame) then
            setSlotValue(RaidGroups, self_, "")
        end

        RaidGroups:PopulateNameList()
        RaidGroups:UpdateSlotTints()
    end)

    return container, container
end

local function createNameRow(self, parent)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetHeight(NAME_ROW_H)
    if not row.SetBackdrop then
        Mixin(row, BackdropTemplateMixin)
    end

    E:SetTemplate(row, "Default")
    row:SetBackdropBorderColor(unpack(E.media.borderColor))
    row:EnableMouse(true)
    row:RegisterForDrag("LeftButton")

    local label = E:CreateFontString(row, nil, "OVERLAY")
    label:SetPoint("LEFT", 4, 0)
    label:SetPoint("RIGHT", -4, 0)
    label:SetJustifyH("LEFT")
    row._label = label

    row:SetScript("OnEnter", function(self_)
        if not self_._dragging then
            setNameRowHover(self_, true)
        end
    end)
    row:SetScript("OnLeave", function(self_)
        setNameRowHover(self_, false)
    end)

    row:SetScript("OnDragStart", function(self_)
        if not self_._playerName or self_._playerName == "" then
            return
        end
        self_._dragging = true
        self_:SetAlpha(0.35)
        startDragPreview(RaidGroups,
            RaidGroups:GetAssignmentDisplayName(self_._assignmentIdentity or self_._playerName), self_._r, self_._g,
            self_._b)
    end)

    row:SetScript("OnDragStop", function(self_)
        if not self_._dragging then
            return
        end
        self_._dragging = nil
        resetNameRowVisual(self_)
        stopDragPreview(RaidGroups)

        local target = RaidGroups:FindSlotUnderCursor()
        if target and self_._playerName then
            setSlotValue(RaidGroups, target, self_._assignmentIdentity or self_._playerName)
        end
        RaidGroups:PopulateNameList()
        RaidGroups:UpdateSlotTints()
    end)

    row:SetScript("OnHide", function(self_)
        if self_._dragging then
            self_._dragging = nil
            stopDragPreview(RaidGroups)
        end
        self_:SetAlpha(1)
        setNameRowHover(self_, false)
    end)

    return row
end

function RaidGroups:EnsureVisibleRowCapacity(capacity)
    self._visibleRows = self._visibleRows or {}
    local content = self._nameListContent
    if not content then
        return
    end
    for i = #self._visibleRows + 1, capacity do
        self._visibleRows[i] = createNameRow(self, content)
    end
end

function RaidGroups:GetUsedSlotNames()
    local used = {}
    if not self._slots then
        return used
    end
    for _, group in ipairs(self._slots) do
        for _, eb in ipairs(group) do
            if eb.usedName and eb.usedName ~= "" then
                used[self:GetAssignmentIdentityKey(eb.usedName)] = true
            end
            if eb.assignmentName and eb.assignmentName ~= "" then
                used[self:GetAssignmentIdentityKey(eb.assignmentName)] = true
            end
        end
    end
    return used
end

function RaidGroups:BuildAvailableList()
    if not self._editor then
        return {}
    end
    local source = self._editor._listSource
    if not source then
        return {}
    end

    local realm = GetNormalizedRealmName()
    local all = {}

    if source == "raid" and (IsInRaid() or IsInGroup()) then
        for i = 1, GetNumGroupMembers() do
            local name, _, _, _, _, class, _, _, _, _, _, _, server = GetRaidRosterInfo(i)
            if name then
                local display = (server and server ~= "" and server ~= realm) and (name .. "-" .. server) or name
                tinsert(all, {
                    name = display,
                    class = class,
                    order = i
                })
            end
        end
    elseif source == "guild" then
        for _, entry in ipairs(E:GetGuildCache() or {}) do
            tinsert(all, {
                name = entry.name,
                class = entry.class,
                order = entry.rank
            })
        end
    end

    local aliases, nicknameAliases = select(5, self:BuildRaidRosterMaps())
    local used = self:GetUsedSlotNames()
    local out = {}
    for _, p in ipairs(all) do
        local identity = self:GetAssignmentIdentity(p.name, aliases, nicknameAliases)
        if not used[self:GetAssignmentIdentityKey(identity)] then
            p.assignmentIdentity = identity
            tinsert(out, p)
        end
    end
    return out
end

function RaidGroups:RefreshVisibleRows()
    local scroll = self._nameListScroll
    local content = self._nameListContent
    if not scroll or not content then
        return
    end

    local list = self._nameList or {}
    content:SetHeight(math.max(1, #list * NAME_ROW_H))
    scroll:UpdateScrollChildRect()
    local maxY = math.max(0, (content:GetHeight() or 0) - (scroll:GetHeight() or 0))
    if (scroll:GetVerticalScroll() or 0) > maxY then
        scroll:SetVerticalScroll(maxY)
    end

    -- Nothing to show. Hide any existing rows and bail before creating more
    if #list == 0 then
        if self._visibleRows then
            for _, row in ipairs(self._visibleRows) do
                row:Hide()
            end
        end
        return
    end

    local viewH = scroll:GetHeight()
    if not viewH or viewH <= 0 then
        return
    end
    local offset = scroll:GetVerticalScroll() or 0
    local capacity = math.ceil(viewH / NAME_ROW_H) + 2

    self:EnsureVisibleRowCapacity(capacity)

    local firstIdx = math.max(1, math.floor(offset / NAME_ROW_H) + 1)

    for i, row in ipairs(self._visibleRows) do
        local idx = firstIdx + i - 1
        local player = list[idx]
        if player then
            if row._dragging then
                -- Don't mess a row that's mid-drag, leave it alone
                row:Show()
            else
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(idx - 1) * NAME_ROW_H)
                row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
                row._playerName = player.name
                row._assignmentIdentity = player.assignmentIdentity
                local r, g, b = classColor(player.class)
                row._r, row._g, row._b = r, g, b
                row._label:SetText(self:GetAssignmentDisplayName(player.assignmentIdentity or player.name))
                row._label:SetTextColor(r, g, b)
                row:Show()
                resetNameRowVisual(row)
            end
        else
            row:Hide()
        end
    end
end

-- Size the available-list frame to fit its content
function RaidGroups:UpdateNameListHeight()
    local frame = self._nameListFrame
    local leftCol = self._nameListLeftCol
    local header = self._nameListHeader
    if not (frame and leftCol and header) then
        return
    end
    local rows = #(self._nameList or {})
    local desired = rows * NAME_ROW_H + 8
    if self._nameListFixedHeight then
        return
    end

    local headerBottom = header:GetBottom()
    local colBottom = leftCol:GetBottom()
    local maxH = (headerBottom and colBottom) and math.max(NAME_ROW_H * 3 + 8, headerBottom - colBottom - 4) or 300
    frame:SetHeight(math.min(math.max(NAME_ROW_H + 8, desired), maxH))
end

function RaidGroups:RefreshListScrollbar()
    local sf = self._nameListSF
    if not sf or not sf.scrollbar or not sf.scrollbar.frame then
        return
    end
    local content = sf.content
    local scroll = sf.scroll
    if not content or not scroll then
        return
    end
    local contentH = content:GetHeight() or 0
    local viewportH = scroll:GetHeight() or 0
    self._nameListScrollbarShouldShow = (contentH - viewportH) > 0.5
    if self._nameListScrollbarShouldShow then
        if sf.scrollbar.Refresh then
            sf.scrollbar.Refresh()
        end
    else
        sf.scrollbar.frame:Hide()
    end
end

function RaidGroups:PopulateNameList()
    self._nameList = self:BuildAvailableList()
    self:UpdateNameListHeight()
    self:RefreshVisibleRows()
    self:RefreshListScrollbar()
end

local TINT_DEFAULT = {0.07, 0.07, 0.07, 1.0}
local TINT_MISSING = {0.55, 0.15, 0.15, 0.8}
local TINT_EXTRA = {0.55, 0.50, 0.10, 0.8}

local function setDefaultSlotTint(container)
    local bg = E.media and E.media.backdropColor or TINT_DEFAULT
    container:SetBackdropColor(bg[1] or 0.07, bg[2] or 0.07, bg[3] or 0.07, bg[4] or 1)
end

function RaidGroups:UpdateSlotTints()
    if not self._slots then
        return
    end
    if not (IsInRaid() or IsInGroup()) then
        for _, group in ipairs(self._slots) do
            for _, eb in ipairs(group) do
                setDefaultSlotTint(eb._container)
            end
        end
        return
    end

    local currentGroup, _, _, _, aliases, nicknameAliases = self:BuildRaidRosterMaps()

    for _, group in ipairs(self._slots) do
        for _, eb in ipairs(group) do
            local identity = eb.assignmentName or eb.usedName
            if identity and identity ~= "" then
                local resolvedName = self:ResolveRosterAssignmentName(identity, aliases, nicknameAliases)
                if not resolvedName then
                    eb._container:SetBackdropColor(unpack(TINT_MISSING))
                elseif currentGroup[resolvedName] and currentGroup[resolvedName] >= 7 then
                    eb._container:SetBackdropColor(unpack(TINT_EXTRA))
                else
                    setDefaultSlotTint(eb._container)
                end
            else
                setDefaultSlotTint(eb._container)
            end
        end
    end
end

function RaidGroups:ClearSlots()
    if not self._slots then
        return
    end
    for _, group in ipairs(self._slots) do
        for _, eb in ipairs(group) do
            eb:SetText("")
            eb.usedName = nil
            eb.assignmentName = nil
            setDefaultSlotTint(eb._container)
        end
    end
    self:PopulateNameList()
end

function RaidGroups:GetEditorNote()
    return self._assignmentNote or ""
end

function RaidGroups:SetEditorNote(text)
    self._assignmentNote = tostring(text or "")
    self:RefreshAssignmentNoteEditor()
end

function RaidGroups:RefreshAssignmentNoteEditor()
    local editor = self._editor and self._editor._noteEditor
    if editor and editor.Refresh then
        editor.Refresh()
    end
end

function RaidGroups:ImportRosterToSlots()
    if not self._slots then
        return
    end
    self:ClearSlots()
    if not (IsInRaid() or IsInGroup()) then
        E:Printf(L["RG_NotInRaid"])
        return
    end
    local realm = GetNormalizedRealmName()
    local byGroup = {}
    for i = 1, GetNumGroupMembers() do
        local name, _, subgroup, _, _, class, _, _, _, _, _, _, server = GetRaidRosterInfo(i)
        if name and subgroup and subgroup <= GROUP_COUNT then
            byGroup[subgroup] = byGroup[subgroup] or {}
            local display = (server and server ~= "" and server ~= realm) and (name .. "-" .. server) or name
            tinsert(byGroup[subgroup], {
                name = display,
                class = class
            })
        end
    end
    local aliases, nicknameAliases = select(5, self:BuildRaidRosterMaps())
    for g = 1, GROUP_COUNT do
        local entries = byGroup[g] or {}
        for s = 1, SLOTS_PER_GROUP do
            local eb = self._slots[g][s]
            local entry = entries[s]
            if entry then
                setSlotValue(self, eb, entry.name, aliases, nicknameAliases)
            end
        end
    end
    self:PopulateNameList()
    self:UpdateSlotTints()
end

function RaidGroups:SplitRaidIntoSlots()
    if not self._slots then
        return false
    end

    local groups, err = self:BuildCurrentRaidSplitGroups()
    if not groups then
        if err then
            E:Printf(err)
        end
        return false
    end
    if not self:ApplyGroups(self:GroupsToList(groups), false, true) then
        return false
    end

    clearAllEditFocus(self._editor)
    self:ClearSlots()
    local aliases, nicknameAliases = select(5, self:BuildRaidRosterMaps())
    for groupNum = 1, GROUP_COUNT do
        for slotNum = 1, SLOTS_PER_GROUP do
            local name = groups[groupNum] and groups[groupNum][slotNum]
            if name and name ~= "" then
                setSlotValue(self, self._slots[groupNum][slotNum], name, aliases, nicknameAliases)
            end
        end
    end
    self:PopulateNameList()
    self:UpdateSlotTints()
    return true
end

function RaidGroups:GetEditorAssignmentList()
    if not self._slots then
        return
    end
    local list = {}
    local counts = {}
    for g = 1, GROUP_COUNT do
        for s = 1, SLOTS_PER_GROUP do
            local eb = self._slots[g][s]
            local name = eb.assignmentName or eb.usedName or ""
            list[(g - 1) * SLOTS_PER_GROUP + s] = name
            if name ~= "" then
                local identityKey = self:GetAssignmentIdentityKey(name)
                if counts[identityKey] then
                    E:Printf(L["RG_DuplicateOnApply"], self:GetAssignmentDisplayName(name))
                    return
                end
                counts[identityKey] = 1
            end
        end
    end
    return list
end

function RaidGroups:ApplyFromEditor()
    local list = self:GetEditorAssignmentList()
    if not list then
        return
    end
    self:ApplyAssignment(list, self:GetEditorNote())
end

function RaidGroups:SortGroupsOnlyFromEditor()
    local list = self:GetEditorAssignmentList()
    if not list then
        return
    end
    self:ApplyGroups(list)
end

function RaidGroups:GetRosterExportString()
    if not (IsInRaid() or IsInGroup()) then
        return ""
    end
    local realm = GetNormalizedRealmName()
    local out = {}
    for i = 1, GetNumGroupMembers() do
        local name = GetRaidRosterInfo(i)
        if name then
            local base, server = strmatch(name, "^(.-)%-(.+)$")
            if not base then
                base, server = name, realm
            end
            tinsert(out, base .. "-" .. (server or realm))
        end
    end
    return tconcat(out, "\n")
end

function RaidGroups:LoadPresetIntoSlots(dataString, note, presetName)
    if not self._slots or not dataString then
        return false
    end
    local assignment, err = self:PresetStringToAssignment(dataString)
    if not assignment then
        if err then
            E:Printf(err)
        end
        return false
    end
    local groups = assignment.groups
    if note == nil then
        note = assignment.note
    end

    self:ClearSlots()
    local aliases, nicknameAliases = select(5, self:BuildRaidRosterMaps())
    for gnum = 1, GROUP_COUNT do
        if self._slots[gnum] then
            for slotNum = 1, SLOTS_PER_GROUP do
                local eb = self._slots[gnum][slotNum]
                local name = groups[gnum] and groups[gnum][slotNum]
                if name and name ~= "" then
                    setSlotValue(self, eb, name, aliases, nicknameAliases)
                end
            end
        end
    end
    self:SetEditorNote(note or "")
    self:PopulateNameList()
    self:UpdateSlotTints()
    if presetName then
        self._selectedPreset = presetName
        self._loadedPreset = presetName
        self:RefreshPresetList(presetName)
    end
    return true
end

function RaidGroups:SaveCurrentSlotsAsPreset(name)
    name = name and strtrim(name) or ""
    if name == "" then
        return false, L["RG_ErrorNameEmpty"]
    end
    -- check if any slot has data
    local hasData = false
    for _, group in ipairs(self._slots) do
        for _, eb in ipairs(group) do
            if (eb.assignmentName and eb.assignmentName ~= "") or (eb.usedName and eb.usedName ~= "") then
                hasData = true
                break
            end
        end
        if hasData then
            break
        end
    end
    if not hasData then
        return false, L["RG_EmptyPreset"]
    end
    local data = self:SerializeSlots(self._slots)
    return self:SavePreset(name, data, self:GetEditorNote())
end

-- Builds the editor frame: actions, presets, groups, players and the note.
-- The Raid Assignments page hosts it (see RaidGroupSettings.lua).
function RaidGroups:BuildEditor()
    if self._editor then
        return self._editor
    end

    local f = CreateFrame("Frame", "ART_RaidGroupsEditor", UIParent)
    f:SetSize(800, 460)
    f:Hide()
    self._editor = f

    local PAD = T.CARD_PAD or 12
    local GAP = 8
    local BTN_H = 24
    local GROUP_PITCH = SLOT_H + 6
    local LIST_W = 178
    local LABEL_W = 58
    local NOTE_H = 100
    local HEAD_H = 22

    local function setAvailableListShown(shown)
        if RaidGroups._nameListHeader then
            RaidGroups._nameListHeader:SetShown(not shown)
        end
        if RaidGroups._nameListFrame then
            RaidGroups._nameListFrame:SetShown(shown)
        end
    end

    local function panel()
        return CreateFrame("Frame", nil, f)
    end
    local function heading(parent, text)
        local label = T:Label(parent, {text = text})
        label.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, -8)
        local fs
        for _, region in ipairs({label.frame:GetRegions()}) do
            if region.SetTextColor then fs = region end
        end
        if fs then E:RegisterAccentText(fs) end
        return label
    end

    -- actions
    local actionBar = panel()
    actionBar:SetHeight(BTN_H)

    local function actionButton(textKey, onClick, tooltipKey)
        return T:Button(actionBar, {
            text = L[textKey],
            width = 90,
            height = BTN_H,
            tooltip = tooltipKey and {title = L[textKey], desc = L[tooltipKey]} or nil,
            onClick = onClick
        })
    end
    local splitRaidBtn = actionButton("RG_SplitRaid", function() RaidGroups:SplitRaidIntoSlots() end, "RG_SplitRaidDesc")
    local getRosterBtn = actionButton("RG_GetRoster", function() RaidGroups:ImportRosterToSlots() end)
    local clearBtn = actionButton("RG_Clear", function() RaidGroups:ClearSlots() end)
    local exportRosterBtn = actionButton("RG_ExportRoster", function()
        local text = RaidGroups:GetRosterExportString()
        if text == "" then
            E:Printf(L["RG_NotInRaid"])
            return
        end
        ART.RaidGroupsUI:ShowRosterViewer(RaidGroups._editor, text)
    end)
    local sortGroupsOnlyBtn = actionButton("RG_SortGroupsOnly", function() RaidGroups:SortGroupsOnlyFromEditor() end)
    local applyBtn = actionButton("RG_ApplyAssignment", function() RaidGroups:ApplyFromEditor() end)
    local leftActions = {splitRaidBtn, getRosterBtn, clearBtn, exportRosterBtn}
    local rightActions = {applyBtn, sortGroupsOnlyBtn}

    local function fitButton(b, minimum)
        local textW = b.label and b.label:GetStringWidth() or 0
        b.frame:SetWidth(math.max(minimum or 0, math.floor(textW + 0.5) + 22))
    end

    -- presets
    local presetPanel = panel()
    local presetHeader = T:Label(presetPanel, {text = L["RG_Preset"] or "Preset"})

    self._selectedPreset = self._selectedPreset or nil
    self._loadedPreset = self._loadedPreset or nil
    local refreshPresetButtons = function()
    end

    local presetDropdown = T:Dropdown(presetPanel, {
        placeholder = L["RG_SelectPreset"],
        values = function()
            local t = {}
            for _, preset in ipairs(RaidGroups:GetPresets()) do
                t[preset.name] = preset.name
            end
            return t
        end,
        get = function()
            local cur = RaidGroups._selectedPreset
            if cur and RaidGroups:GetPresetByName(cur) then
                return cur
            end
            local first = RaidGroups:GetPresets()[1]
            RaidGroups._selectedPreset = first and first.name or nil
            return RaidGroups._selectedPreset
        end,
        onChange = function(key)
            RaidGroups._selectedPreset = key
            if RaidGroups._loadedPreset ~= key then
                RaidGroups._loadedPreset = nil
            end
            refreshPresetButtons()
        end,
        buttonHeight = 24
    })
    f._presetDropdown = presetDropdown

    local function currentPresetName()
        local name = RaidGroups._selectedPreset
        if name and RaidGroups:GetPresetByName(name) then
            return name
        end
    end

    local function currentLoadedPresetName()
        local name = RaidGroups._loadedPreset
        if name and name == RaidGroups._selectedPreset and RaidGroups:GetPresetByName(name) then
            return name
        end
    end

    local function needsSelection(fn)
        return function()
            local name = currentPresetName()
            if not name then
                return
            end
            fn(name)
        end
    end

    local function presetButton(text, onClick, disabled)
        return T:Button(presetPanel, {text = text, width = 60, height = BTN_H, onClick = onClick, disabled = disabled})
    end

    local loadBtn = presetButton(L["RG_Load"], needsSelection(function(name)
        local preset = RaidGroups:GetPresetByName(name)
        if preset then
            RaidGroups:LoadPresetIntoSlots(preset.data, preset.note, name)
        end
    end))

    local saveCurrentBtn = presetButton(L["Save"] or "Save", function()
        local name = currentLoadedPresetName()
        if not name then
            return
        end
        local ok, err = RaidGroups:SaveCurrentSlotsAsPreset(name)
        if not ok then
            if err then
                E:Printf(err)
            end
            return
        end
        RaidGroups._selectedPreset = name
        RaidGroups._loadedPreset = name
        RaidGroups:RefreshPresetList(name)
    end, function()
        return currentLoadedPresetName() == nil
    end)

    local saveBtn = presetButton(L["RG_SaveAsNew"] or "Save as new", function()
        ART.RaidGroupsUI:ShowSavePresetPrompt(RaidGroups._editor, function(name)
            RaidGroups._selectedPreset = name
            RaidGroups._loadedPreset = name
            RaidGroups:RefreshPresetList(name)
        end)
    end)

    local renameBtn = presetButton(L["RG_Rename"], needsSelection(function(name)
        local wasLoaded = RaidGroups._loadedPreset == name
        ART.RaidGroupsUI:ShowRenamePrompt(RaidGroups._editor, name, function(newName)
            RaidGroups._selectedPreset = newName
            if wasLoaded then
                RaidGroups._loadedPreset = newName
            end
            RaidGroups:RefreshPresetList(newName)
        end)
    end))

    local deleteBtn = presetButton(L["RG_Delete"], needsSelection(function(name)
        ART.RaidGroupsUI:ShowDeleteConfirm(RaidGroups._editor, name, function()
            if RaidGroups._loadedPreset == name then
                RaidGroups._loadedPreset = nil
            end
            RaidGroups:RefreshPresetList()
        end)
    end))

    local importBtn = presetButton(L["Import"], function()
        ART.RaidGroupsUI:ShowImportPrompt(RaidGroups._editor, function(name)
            if not name then
                return
            end
            RaidGroups._selectedPreset = name
            RaidGroups:RefreshPresetList(name)
            local preset = RaidGroups:GetPresetByName(name)
            if preset then
                RaidGroups:LoadPresetIntoSlots(preset.data, preset.note, name)
            end
        end)
    end)

    local exportBtn = presetButton(L["Export"], needsSelection(function(name)
        ART.RaidGroupsUI:ShowExportViewer(RaidGroups._editor, name)
    end))

    local presetBtns = {loadBtn, saveCurrentBtn, saveBtn, renameBtn, deleteBtn, importBtn, exportBtn}
    refreshPresetButtons = function()
        for _, b in ipairs(presetBtns) do
            if b.Refresh then
                b.Refresh()
            end
        end
    end
    f._refreshPresetButtons = refreshPresetButtons

    -- 8 groups of 5 slots
    local centreCol = panel()
    heading(centreCol, L["RG_Groups"] or "Groups")

    self._slots = {}
    local groupLabels, slotContainers = {}, {}
    for g = 1, GROUP_COUNT do
        local label = E:CreateFontString(centreCol, nil, "OVERLAY")
        label:SetText(strformat(L["RG_GroupN"], g))
        E:RegisterAccentText(label)
        groupLabels[g] = label

        self._slots[g] = {}
        slotContainers[g] = {}
        for s = 1, SLOTS_PER_GROUP do
            local eb, container = createSlotEditBox(self, centreCol, g, s)
            self._slots[g][s] = eb
            slotContainers[g][s] = container
        end
    end

    -- players you can drag into a group
    local leftCol = panel()
    local srcHeader = heading(leftCol, L["RG_Players"] or "Players")

    local raidChk = T:Checkbox(leftCol, {
        text = L["Raid"],
        onChange = function(_, checked)
            if checked then
                f._guildChk.SetChecked(false)
                f._listSource = "raid"
            else
                f._listSource = nil
            end
            setAvailableListShown(f._listSource ~= nil)
            if RaidGroups._nameListScroll then
                RaidGroups._nameListScroll:SetVerticalScroll(0)
            end
            RaidGroups:PopulateNameList()
        end
    })
    raidChk.frame:SetPoint("TOPLEFT", srcHeader.frame, "BOTTOMLEFT", 0, -6)

    local guildChk = T:Checkbox(leftCol, {
        text = L["Guild"],
        onChange = function(_, checked)
            if checked then
                f._raidChk.SetChecked(false)
                f._listSource = "guild"
                E:EnsureGuildCache()
            else
                f._listSource = nil
            end
            setAvailableListShown(f._listSource ~= nil)
            if RaidGroups._nameListScroll then
                RaidGroups._nameListScroll:SetVerticalScroll(0)
            end
            RaidGroups:PopulateNameList()
        end
    })
    guildChk.frame:SetPoint("LEFT", raidChk.frame, "RIGHT", 10, 0)

    f._raidChk, f._guildChk = raidChk, guildChk

    -- shown while no list is picked
    local listHeader = T:Label(leftCol, {
        text = L["RG_PickSource"] or "Tick Raid or Guild to list players"
    })
    listHeader.frame:SetPoint("TOPLEFT", raidChk.frame, "BOTTOMLEFT", 0, -10)

    local listSF = T:ScrollFrame(leftCol, {
        chrome = false,
        autoWidth = true,
        minContentWidth = LIST_W - PAD * 2 - 16,
        mouseWheelStep = NAME_ROW_H,
        scrollbarWidth = 10,
        scrollbarGap = 4
    })

    listSF.frame:SetPoint("TOPLEFT", raidChk.frame, "BOTTOMLEFT", 0, -8)
    listSF.frame:SetPoint("BOTTOMRIGHT", leftCol, "BOTTOMRIGHT", -PAD, PAD)
    listSF.scroll:HookScript("OnSizeChanged", listSF.ApplyAutoWidth)
    self._nameListFrame = listSF.frame
    self._nameListLeftCol = leftCol
    self._nameListHeader = listHeader.frame
    self._nameListSF = listSF
    self._nameListFixedHeight = true
    self._nameListScrollbarShouldShow = false

    if listSF.scrollbar and listSF.scrollbar.frame then
        hooksecurefunc(listSF.scrollbar.frame, "Show", function(barFrame)
            if not RaidGroups._nameListScrollbarShouldShow then
                barFrame:Hide()
            end
        end)
    end

    local scroll = listSF.scroll
    local refreshPending = false
    scroll:HookScript("OnVerticalScroll", function()
        if refreshPending then
            return
        end
        refreshPending = true
        C_Timer.After(0.05, function()
            refreshPending = false
            RaidGroups:RefreshVisibleRows()
        end)
    end)
    scroll:HookScript("OnSizeChanged", function()
        RaidGroups:RefreshVisibleRows()
        RaidGroups:RefreshListScrollbar()
    end)
    -- Hide the whole listSF frame until source picked
    listSF.frame:Hide()
    self._nameListScroll = scroll

    local content = listSF.content
    content:SetSize(LIST_W - PAD * 2 - 16, 1)
    self._nameListContent = content

    -- the note that goes out with the groups
    local notePanel = panel()
    local noteHeader = heading(notePanel, L["RG_MainNote"] or "Main Note")

    local noteEditor = T:MultilineEditBox(notePanel, {
        lines = 4,
        get = function()
            return RaidGroups:GetEditorNote()
        end,
        onTextChanged = function(text, userInput)
            if userInput then
                RaidGroups._assignmentNote = text or ""
            end
        end
    })
    noteEditor.frame:SetPoint("TOPLEFT", noteHeader.frame, "BOTTOMLEFT", 0, -4)
    noteEditor.frame:SetPoint("BOTTOMRIGHT", notePanel, "BOTTOMRIGHT", -PAD, PAD)
    noteEditor.box:ClearAllPoints()
    noteEditor.box:SetPoint("TOPLEFT", noteEditor.frame, "TOPLEFT", 0, 0)
    noteEditor.box:SetPoint("BOTTOMRIGHT", noteEditor.frame, "BOTTOMRIGHT", 0, 0)
    f._noteEditor = noteEditor

    -- everything is placed from the size the page gives the editor
    local function layout()
        local W, H = f:GetWidth() or 0, f:GetHeight() or 0
        if W < 200 or H < 200 then return end

        actionBar:ClearAllPoints()
        actionBar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        actionBar:SetWidth(W)
        local x = 0
        for _, b in ipairs(leftActions) do
            fitButton(b, 78)
            b.frame:ClearAllPoints()
            b.frame:SetPoint("LEFT", actionBar, "LEFT", x, 0)
            x = x + b.frame:GetWidth() + 6
        end
        x = 0
        for _, b in ipairs(rightActions) do
            fitButton(b, 78)
            b.frame:ClearAllPoints()
            b.frame:SetPoint("RIGHT", actionBar, "RIGHT", -x, 0)
            x = x + b.frame:GetWidth() + 6
        end
        local y = BTN_H + GAP

        -- presets: label, list, then the buttons; they wrap when the page is narrow
        local innerW = W - PAD * 2
        local buttonsW = 0
        for _, b in ipairs(presetBtns) do
            fitButton(b, 56)
            buttonsW = buttonsW + b.frame:GetWidth() + 4
        end
        local labelW = presetHeader.frame:GetWidth() + 10
        local oneRow = innerW - labelW - buttonsW >= 150
        local dropW = oneRow and math.min(260, innerW - labelW - buttonsW) or (innerW - labelW)
        local presetH = oneRow and (BTN_H + 12) or (BTN_H * 2 + 18)
        presetPanel:ClearAllPoints()
        presetPanel:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
        presetPanel:SetSize(W, presetH)
        presetHeader.frame:ClearAllPoints()
        presetHeader.frame:SetPoint("LEFT", presetPanel, "TOPLEFT", PAD, -(8 + BTN_H / 2))
        presetDropdown.frame:ClearAllPoints()
        presetDropdown.frame:SetPoint("TOPLEFT", presetPanel, "TOPLEFT", PAD + labelW, -6)
        presetDropdown.frame:SetWidth(dropW)
        local bx = oneRow and (PAD + labelW + dropW + 8) or PAD
        local by = oneRow and 6 or (6 + BTN_H + 6)
        for _, b in ipairs(presetBtns) do
            b.frame:ClearAllPoints()
            b.frame:SetPoint("TOPLEFT", presetPanel, "TOPLEFT", bx, -by)
            bx = bx + b.frame:GetWidth() + 4
        end
        T:DrawCard(f, "presets", 0, y, W, presetH)
        y = y + presetH + GAP

        -- groups on the left, players on the right
        -- the groups take what their 8 rows need; the note gets the rest
        local groupsH = HEAD_H + 10 + GROUP_COUNT * GROUP_PITCH + 6
        local mainH = groupsH
        local groupsW = W - LIST_W - GAP
        centreCol:ClearAllPoints()
        centreCol:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
        centreCol:SetSize(groupsW, mainH)
        local slotW = math.max(60, math.floor((groupsW - PAD * 2 - LABEL_W - (SLOTS_PER_GROUP - 1) * SLOT_GAP) / SLOTS_PER_GROUP))
        local pitch = math.min(GROUP_PITCH + 8, math.floor((mainH - HEAD_H - 16) / GROUP_COUNT))
        for g = 1, GROUP_COUNT do
            local rowY = -(HEAD_H + 10) - (g - 1) * pitch
            groupLabels[g]:ClearAllPoints()
            groupLabels[g]:SetPoint("LEFT", centreCol, "TOPLEFT", PAD, rowY - SLOT_H / 2)
            for s = 1, SLOTS_PER_GROUP do
                local container = slotContainers[g][s]
                container:ClearAllPoints()
                container:SetPoint("TOPLEFT", centreCol, "TOPLEFT", PAD + LABEL_W + (s - 1) * (slotW + SLOT_GAP), rowY)
                container:SetWidth(slotW)
            end
        end
        T:DrawCard(f, "groups", 0, y, groupsW, mainH)

        leftCol:ClearAllPoints()
        leftCol:SetPoint("TOPLEFT", f, "TOPLEFT", groupsW + GAP, -y)
        leftCol:SetSize(LIST_W, mainH)
        T:DrawCard(f, "players", groupsW + GAP, y, LIST_W, mainH)
        y = y + mainH + GAP

        notePanel:ClearAllPoints()
        notePanel:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
        notePanel:SetSize(W, math.max(60, H - y))
        T:DrawCard(f, "note", 0, y, W, math.max(60, H - y))

        RaidGroups:RefreshVisibleRows()
        RaidGroups:RefreshListScrollbar()
    end
    f._layout = layout
    f:SetScript("OnSizeChanged", layout)
    layout()

    -- populate preset list
    self:RefreshPresetList()

    f:SetScript("OnShow", function()
        layout()
        E:InvalidateRosterCache()
        -- in a group the players you can place are listed straight away
        if not f._listSource and IsInGroup and IsInGroup() then
            f._listSource = "raid"
            raidChk.SetChecked(true)
            guildChk.SetChecked(false)
        end
        RaidGroups:PopulateNameList()
        RaidGroups:UpdateSlotTints()
        RaidGroups:RefreshPresetList()
        RaidGroups:RefreshAssignmentNoteEditor()
        setAvailableListShown(f._listSource ~= nil)
    end)
    f:SetScript("OnHide", function()
        stopDragPreview(RaidGroups)
        if f._raidChk then
            f._raidChk.SetChecked(false)
        end
        if f._guildChk then
            f._guildChk.SetChecked(false)
        end
        f._listSource = nil
        setAvailableListShown(false)
    end)

    return f
end

function RaidGroups:RefreshPresetList(touchedName)
    local f = self._editor
    if not f or not f._presetDropdown then
        return
    end

    -- Bias the selected preset based on what just changed
    if touchedName and self:GetPresetByName(touchedName) then
        self._selectedPreset = touchedName
    elseif self._selectedPreset and not self:GetPresetByName(self._selectedPreset) then
        local first = self:GetPresets()[1]
        self._selectedPreset = first and first.name or nil
    end
    if self._loadedPreset and not self:GetPresetByName(self._loadedPreset) then
        self._loadedPreset = nil
    end

    f._presetDropdown.Refresh()
    if f._refreshPresetButtons then
        f._refreshPresetButtons()
    end
end

-- Opening the editor opens ART on the Raid Assignments page.
local function optionsWindow()
    local ui = E.OptionsUI
    return ui, ui and (ui.GetMainFrame and ui:GetMainFrame() or ui.mainFrame)
end

function RaidGroups:OpenEditor()
    if not self:IsEnabled() then
        return
    end
    if E.InitializeOptionsUI then
        E:InitializeOptionsUI()
    end
    local ui, frame = optionsWindow()
    if not ui then
        return
    end
    if not (frame and frame:IsShown()) and ui.Toggle then
        ui:Toggle()
    end
    if ui.SelectCategory then
        ui:SelectCategory("RaidGroups")
    end
end

function RaidGroups:CloseEditor()
    local ui, frame = optionsWindow()
    if ui and frame and frame:IsShown() and ui.currentKey == "RaidGroups" and ui.Toggle then
        ui:Toggle()
    end
end

function RaidGroups:ToggleEditor()
    local ui, frame = optionsWindow()
    if ui and frame and frame:IsShown() and ui.currentKey == "RaidGroups" then
        self:CloseEditor()
    else
        self:OpenEditor()
    end
end

local editorEvents = E:NewCallbackHandle()

editorEvents:RegisterMessage("ART_ROSTER_INVALIDATED", function()
    local editor = RaidGroups._editor
    if not editor or not editor:IsShown() then
        return
    end
    refreshSlotBindings(RaidGroups)
    if editor._listSource == "raid" or editor._listSource == "guild" then
        RaidGroups:PopulateNameList()
    end
    RaidGroups:UpdateSlotTints()
end)

editorEvents:RegisterMessage("ART_RAIDGROUPS_PRESETS_CHANGED", function(_, touchedName)
    if RaidGroups._editor then
        RaidGroups:RefreshPresetList(touchedName)
    end
end)

editorEvents:RegisterMessage("ART_NICKNAME_CHANGED", function()
    local f = RaidGroups._editor
    if not f or not f:IsShown() then
        return
    end
    refreshSlotBindings(RaidGroups)
    RaidGroups:PopulateNameList()
    RaidGroups:UpdateSlotTints()
end)

editorEvents:RegisterMessage("ART_RAIDGROUPS_DISABLED", function()
    if RaidGroups._editor and RaidGroups._editor:IsShown() then
        RaidGroups._editor:Hide()
    end
end)

editorEvents:RegisterMessage("ART_MEDIA_UPDATED", function()
    if sharedSlotEditBox then
        applyEditBoxFont(sharedSlotEditBox)
    end
    RaidGroups:UpdateSlotTints()
end)
