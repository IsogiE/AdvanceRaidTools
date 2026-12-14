local E, L = unpack(ART)
local CreateFrame = CreateFrame
local T = E.Templates
local P = E.TemplatePrivate

-- =============================================================================
-- Settings rows
-- -----------------------------------------------------------------------------
-- Every page is one column of rows: the name of the setting on the left, its
-- control on the right. Controls that belong together share one row
-- ("Border  [x] [Pixel v] [1] [colour]"). Numbers are typed or nudged in a
-- small box. Pages built by hand and pages built from option tables both go
-- through T:PlanRows + T:LayoutRows.
-- =============================================================================

local c_textDim, c_text, c_border, c_accent = P.c_textDim, P.c_text, P.c_border, P.c_accent
local fontPath, fontSize, fontOutline = P.fontPath, P.fontSize, P.fontOutline
local newFont, shallowCopy, safeCall, evalMaybeFn = P.newFont, P.shallowCopy, P.safeCall, P.evalMaybeFn
local setTemplate, attachTooltip = P.setTemplate, P.attachTooltip

local ROW_H = 24
local ROW_GAP = 4
local NUM_W = 78
local NUM_BTN_W = 15
local INLINE_GAP = 6

T.ROW_H = ROW_H

-- =============================================================================
-- T:NumberBox — the one control for every number: [- 12 +]
-- opts: label, get, set | onChange, value, min, max, step, decimals, format,
--       isPercent, disabled, tooltip
-- =============================================================================
function T:NumberBox(parent, opts)
    opts = shallowCopy(opts or {})
    local step = tonumber(opts.step) or 1
    local decimals = opts.decimals
    if decimals == nil then
        decimals = (step >= 1) and 0 or ((step >= 0.1) and 1 or 2)
    end
    decimals = math.max(0, math.floor(tonumber(decimals) or 0))
    local value = tonumber(opts.value) or tonumber(opts.min) or 0

    local function normalize(v)
        v = tonumber(v) or 0
        local factor = 10 ^ decimals
        local scaled = v * factor
        scaled = scaled >= 0 and math.floor(scaled + 0.5) or math.ceil(scaled - 0.5)
        v = scaled / factor
        if opts.min ~= nil then v = math.max(tonumber(opts.min) or v, v) end
        if opts.max ~= nil then v = math.min(tonumber(opts.max) or v, v) end
        return v
    end

    local function fmt(v)
        if type(opts.format) == "function" then
            local ok, out = pcall(opts.format, v)
            if ok and out then return tostring(out) end
        end
        if opts.isPercent then return ("%d%%"):format(math.floor(v * 100 + 0.5)) end
        if decimals > 0 then return string.format("%." .. decimals .. "f", v) end
        return string.format("%.0f", v)
    end

    local function read()
        if type(opts.get) == "function" then
            local v = opts.get()
            if v ~= nil then value = tonumber(v) or value end
        end
        return value
    end

    local container = CreateFrame("Frame", nil, parent)
    container:SetHeight(40)

    local labelFS = newFont(container, 0)
    labelFS:SetTextColor(unpack(c_text()))
    labelFS:SetPoint("TOPLEFT", 0, 0)
    labelFS:SetPoint("TOPRIGHT", 0, 0)
    labelFS:SetJustifyH("LEFT")
    labelFS:SetWordWrap(false)
    labelFS:SetText(opts.label or "")

    local body = CreateFrame("Frame", nil, container, "BackdropTemplate")
    setTemplate(body, "Default")
    body:SetHeight(P.H_EDITBOX)
    body:SetPoint("TOPLEFT", 0, -16)
    body:SetWidth(NUM_W)

    local function nudgeButton(glyph, point)
        local btn = CreateFrame("Button", nil, body)
        btn:SetSize(NUM_BTN_W, P.H_EDITBOX)
        btn:SetPoint(point, body, point, 0, 0)
        local fs = newFont(btn, 0)
        fs:SetText(glyph)
        fs:SetPoint("CENTER", 0, 0)
        fs:SetTextColor(unpack(c_textDim()))
        btn._fs = fs
        return btn
    end
    local minusBtn = nudgeButton("-", "LEFT")
    local plusBtn = nudgeButton("+", "RIGHT")

    local prefixFS = newFont(body, 0)
    prefixFS:SetTextColor(unpack(c_textDim()))
    prefixFS:SetPoint("LEFT", minusBtn, "RIGHT", 1, 0)
    prefixFS:Hide()

    local eb = CreateFrame("EditBox", nil, body)
    eb:SetPoint("TOPLEFT", minusBtn, "TOPRIGHT", 0, -1)
    eb:SetPoint("BOTTOMRIGHT", plusBtn, "BOTTOMLEFT", 0, 1)
    eb:SetAutoFocus(false)
    eb:SetFont(fontPath(), fontSize(), fontOutline())
    eb:SetTextColor(1, 1, 1)
    eb:SetJustifyH("CENTER")
    eb:SetMaxLetters(9)
    E.skinnedFontStrings[eb] = 0

    local state = {disabled = false}

    local function syncText()
        if not eb:HasFocus() then
            eb:SetText(fmt(normalize(read())))
            eb:SetCursorPosition(0)
        end
    end

    local function commit(v)
        v = normalize(v)
        value = v
        if type(opts.set) == "function" then
            safeCall("NumberBox.set", opts.set, v)
        elseif type(opts.onChange) == "function" then
            safeCall("NumberBox.onChange", opts.onChange, v)
        end
        syncText()
    end

    local function commitFromText()
        local txt = eb:GetText() or ""
        local isPct = txt:find("%%") ~= nil
        local n = tonumber((txt:gsub("[^%d%.%-]", "")))
        if n then
            if opts.isPercent and (isPct or n > (tonumber(opts.max) or 1)) then n = n / 100 end
            commit(n)
        else
            syncText()
        end
    end

    eb:SetScript("OnEditFocusGained", function(self_) self_:HighlightText() end)
    eb:SetScript("OnEnterPressed", function(self_) commitFromText(); self_:ClearFocus() end)
    eb:SetScript("OnEscapePressed", function(self_) self_:ClearFocus(); syncText() end)
    eb:SetScript("OnEditFocusLost", function() commitFromText() end)

    local function nudge(delta)
        if state.disabled then return end
        commit(read() + delta)
    end
    minusBtn:SetScript("OnClick", function() nudge(-step) end)
    plusBtn:SetScript("OnClick", function() nudge(step) end)
    body:EnableMouseWheel(true)
    body:SetScript("OnMouseWheel", function(_, dir)
        if eb:HasFocus() then nudge(dir > 0 and step or -step) end
    end)
    for _, btn in ipairs({minusBtn, plusBtn}) do
        btn:SetScript("OnEnter", function(self_)
            if not state.disabled then
                self_._fs:SetTextColor(unpack(c_accent()))
                body:SetBackdropBorderColor(unpack(c_accent()))
            end
        end)
        btn:SetScript("OnLeave", function(self_)
            if not state.disabled then
                self_._fs:SetTextColor(unpack(c_textDim()))
                body:SetBackdropBorderColor(unpack(c_border()))
            end
        end)
    end
    if opts.tooltip then attachTooltip(body, opts.tooltip, opts.tooltipAnchor or "ANCHOR_CURSOR") end

    local function SetDisabled(d)
        state.disabled = d and true or false
        eb:EnableMouse(not state.disabled)
        eb:SetEnabled(not state.disabled)
        minusBtn:EnableMouse(not state.disabled)
        plusBtn:EnableMouse(not state.disabled)
        local txt = state.disabled and c_textDim() or c_text()
        labelFS:SetTextColor(unpack(txt))
        if state.disabled then
            eb:SetTextColor(unpack(c_textDim()))
        else
            eb:SetTextColor(1, 1, 1)
        end
    end

    syncText()
    SetDisabled(evalMaybeFn(opts.disabled, container))

    return {
        frame = container,
        height = 40,
        editBox = eb,
        isNumberBox = true,
        _parts = {kind = "number", label = labelFS, body = body, bodyH = P.H_EDITBOX, labelH = 16, classicH = 40},
        SetValue = function(v)
            value = tonumber(v) or value
            syncText()
        end,
        GetValue = function() return read() end,
        SetMinMax = function(lo, hi) opts.min, opts.max = lo, hi end,
        SetStep = function(s) step = tonumber(s) or step end,
        SetLabel = function(t) labelFS:SetText(t or "") end,
        SetPrefix = function(t)
            prefixFS:SetText(t or "")
            prefixFS:SetShown(t ~= nil and t ~= "")
        end,
        SetDisabled = SetDisabled,
        IsDisabled = function() return state.disabled end,
        Refresh = function()
            syncText()
            SetDisabled(evalMaybeFn(opts.disabled, container))
        end
    }
end

-- T:Slider and T:NumericStepper both draw a number box.
function T:Slider(parent, opts)
    opts = shallowCopy(opts or {})
    -- a 0..1 value is a percentage to the person reading it
    if not opts.format and opts.isPercent == nil and (tonumber(opts.min) or 0) >= 0 and (tonumber(opts.max) or 1) <= 1
        and (tonumber(opts.step) or 0.01) < 1 then
        opts.isPercent = true
        opts.decimals = 2
    end
    return T:NumberBox(parent, opts)
end

function T:NumericStepper(parent, opts)
    return T:NumberBox(parent, opts)
end

-- A range is two numbers: "Keystone levels  [1] to [25]".
function T:RangeSlider(parent, opts)
    opts = shallowCopy(opts or {})
    local minimum, maximum = opts.min or 0, opts.max or 100
    local low, high = opts.low or minimum, opts.high or maximum
    local container = CreateFrame("Frame", nil, parent)
    container:SetHeight(32)

    local labelFS = newFont(container, 0)
    labelFS:SetPoint("LEFT", 0, 0)
    labelFS:SetJustifyH("LEFT")
    labelFS:SetText(opts.label or "")
    labelFS:SetTextColor(unpack(c_text()))

    local lowBox, highBox
    local function changed(commit)
        if opts.onChange then safeCall("RangeSlider.onChange", opts.onChange, low, high) end
        if commit and opts.onCommit then safeCall("RangeSlider.onCommit", opts.onCommit, low, high) end
    end
    lowBox = T:NumberBox(container, {
        min = minimum, max = maximum, step = opts.step or 1,
        get = function() return low end,
        onChange = function(v)
            low = math.min(v, high)
            lowBox.SetValue(low)
            changed(true)
        end,
        disabled = opts.disabled
    })
    highBox = T:NumberBox(container, {
        min = minimum, max = maximum, step = opts.step or 1,
        get = function() return high end,
        onChange = function(v)
            high = math.max(v, low)
            highBox.SetValue(high)
            changed(true)
        end,
        disabled = opts.disabled
    })
    local toFS = newFont(container, 0)
    toFS:SetText(L["to"] or "to")
    toFS:SetTextColor(unpack(c_textDim()))

    local function layout()
        local width = container:GetWidth() or 0
        if width <= 1 then return end
        local ctrlW = T:RowControlWidth(width)
        T:SetRowMode(lowBox, "inline", ctrlW)
        T:SetRowMode(highBox, "inline", ctrlW)
        labelFS:ClearAllPoints()
        labelFS:SetPoint("LEFT", container, "LEFT", T.CARD_PAD, 0)
        highBox.frame:ClearAllPoints()
        highBox.frame:SetPoint("RIGHT", container, "RIGHT", -T.CARD_PAD, 0)
        highBox.frame:SetWidth(62)
        toFS:ClearAllPoints()
        toFS:SetPoint("RIGHT", highBox.frame, "LEFT", -8, 0)
        lowBox.frame:ClearAllPoints()
        lowBox.frame:SetPoint("RIGHT", toFS, "LEFT", -8, 0)
        lowBox.frame:SetWidth(62)
        T:DrawCard(container, "card", 0, 0, width, T.ROW_PITCH)
    end
    container:SetScript("OnSizeChanged", layout)
    layout()

    return {
        frame = container,
        height = T.ROW_PITCH,
        fullWidth = true,
        _relayout = layout,
        SetValues = function(newLow, newHigh)
            low, high = newLow or low, newHigh or high
            lowBox.SetValue(low); highBox.SetValue(high)
        end,
        GetValues = function() return low, high end,
        SetDisabled = function(d) lowBox.SetDisabled(d); highBox.SetDisabled(d) end,
        Refresh = function()
            if type(opts.get) == "function" then
                local l2, h2 = opts.get()
                low, high = l2 or low, h2 or high
            end
            lowBox.Refresh(); highBox.Refresh()
        end
    }
end

-- =============================================================================
-- T:SetRowMode(widget, mode, ctrlW)
--   "row"    name on the left, control in the control column
--   "inline" control only (for rows that hold several controls)
-- Returns false for widgets it does not know (they keep their own layout).
-- =============================================================================
local function inlineWidth(widget)
    local p = widget._parts
    if not p then return nil end
    if p.kind == "number" then return widget._artPrefixed and 74 or 62 end
    if p.kind == "color" then return p.bodyH end
    if p.kind == "dropdown" then return widget._artAnchorControl and 128 or 112 end
    if p.kind == "edit" then return 120 end
    if p.kind == "check" then
        if widget._artHideLabel then return 16 end
        return 16 + 6 + math.ceil((p.label and p.label:GetStringWidth() or 0)) + 4
    end
    if p.kind == "labelbutton" then
        return math.max(70, (p.natural and p.natural() or 80))
    end
    return nil
end

local function buttonWidth(widget)
    local natural = widget.GetNaturalWidth and widget.GetNaturalWidth()
    if not natural or natural <= 0 then
        local fs = widget.button and widget.button.label or widget.label
        natural = fs and fs.GetStringWidth and fs:GetStringWidth() or 60
    end
    return math.max(64, math.ceil(natural) + 22)
end
T.RowInlineWidth = function(_, widget) return inlineWidth(widget) end

local function rowBodyWidth(widget, ctrlW)
    local p = widget._parts
    if p.kind == "number" then return NUM_W end
    if p.kind == "color" then return p.body:GetWidth() or p.bodyH or 18 end
    if p.kind == "labelbutton" then return math.min(ctrlW, math.max(110, (p.natural and p.natural() or 110) + 16)) end
    return math.min(ctrlW, 240)
end

function T:SetRowMode(widget, mode, ctrlW)
    local p = widget and widget._parts
    if not p then return false end
    local f = widget.frame
    if p.kind == "check" then
        if widget.SetCompact then widget.SetCompact(true) end
        if widget.SetSwitch then widget.SetSwitch(mode == "switch") end
        if p.label then p.label:SetShown(not (mode == "inline" and widget._artHideLabel)) end
        return true
    end
    local label, body = p.label, p.body
    if mode == "row" then
        -- name on the left, control on the right edge
        f:SetHeight(ROW_H)
        local bodyW = rowBodyWidth(widget, ctrlW)
        if label then
            label:Show()
            label:ClearAllPoints()
            label:SetPoint("LEFT", f, "LEFT", 0, 0)
            label:SetPoint("RIGHT", f, "RIGHT", -(bodyW + 12), 0)
            label:SetJustifyH("LEFT")
        end
        body:ClearAllPoints()
        body:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        if p.kind ~= "color" then body:SetWidth(bodyW) end
    else
        f:SetHeight(ROW_H)
        if label then label:Hide() end
        body:ClearAllPoints()
        body:SetPoint("LEFT", f, "LEFT", 0, 0)
        if p.kind == "color" then
            -- keeps its own size
        elseif p.kind == "number" then
            body:SetWidth(inlineWidth(widget))
        else
            body:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        end
    end
    return true
end

-- =============================================================================
-- Families: controls that describe one thing and so share one row.
-- A control's family is read from its label.
-- =============================================================================
local FILLER = {
    enable = true, enabled = true, show = true, use = true, font = true, text = true, size = true,
    color = true, colour = true, outline = true, opacity = true, alpha = true, texture = true,
    background = true, border = true, width = true, height = true, offset = true, x = true, y = true,
    style = true, thickness = true, frame = true, position = true, reset = true, unlock = true, family = true
}

local function labelOf(widget)
    local p = widget._parts
    local fs = (p and p.label) or widget.label
    local text
    if fs and fs.GetText then text = fs:GetText() end
    if (not text or text == "") and widget.button and widget.button.label and widget.button.label.GetText then
        text = widget.button.label:GetText()
    end
    if type(text) ~= "string" then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return text
end
T.RowLabelOf = function(_, widget) return labelOf(widget) end

local function qualifierOf(lower)
    local words = {}
    for word in lower:gmatch("[%a%d']+") do
        if not FILLER[word] then words[#words + 1] = word end
    end
    return table.concat(words, " ")
end

local FAMILY_NAME = {text = "Text", background = "Background", border = "Border", size = "Size", offset = "Offset", position = "Position"}

-- words in a heading that say nothing about what the rows under it belong to
local HINT_NOISE = {appearance = true, settings = true, options = true, display = true, general = true, look = true,
    visuals = true, style = true, position = true, font = true, color = true, colors = true, size = true}
local function cleanHint(hint)
    if type(hint) ~= "string" or hint == "" then return "" end
    local words = {}
    for word in hint:gmatch("%S+") do
        if not HINT_NOISE[word:lower()] then words[#words + 1] = word end
    end
    return table.concat(words, " ")
end

-- returns family, qualifier, role
local function familyOf(widget, hint)
    local p = widget._parts
    local kind = p and p.kind or (widget.isButton and "button") or nil
    if not kind then return nil end
    local text = labelOf(widget)
    if not text or text == "" then return nil end
    local l = text:lower()
    local q = qualifierOf(l)
    if kind == "check" and l:find("unlock", 1, true) then return "position", "", "unlock" end
    if (kind == "labelbutton" or kind == "button") then
        if l:find("reset position", 1, true) or l:find("reset to anchor", 1, true) then return "position", "", "reset" end
        return nil
    end
    if kind == "dropdown" and (l == "anchor" or l == "anchor point" or l:find(" anchor$") or l:find(" anchor point$")) then
        local q2 = (q:gsub("anchor", ""):gsub("point", ""):gsub("^%s+", ""):gsub("%s+$", ""))
        return q2 == "" and "position" or "offset", q2, "anchor"
    end
    if kind == "number" and l:find("border", 1, true) and not l:find("offset", 1, true) then
        return "border", q, (l:find("opacity", 1, true) or l:find("alpha", 1, true)) and "opacity" or "size"
    end
    if kind == "number" then
        local axis = l:match("^x[%s%-]*offset") or l:match("offset x$") or l:match("%sx[%s%-]*offset$")
        if l:find("offset", 1, true) and (l:find("^x") or l:find(" x$") or l:find(" x ")) then
            return q == "" and "position" or "offset", q, "x"
        end
        if l:find("offset", 1, true) and (l:find("^y") or l:find(" y$") or l:find(" y ")) then
            return q == "" and "position" or "offset", q, "y"
        end
        if l == "width" or l:find(" width$") then return "size", q, "w" end
        if l == "height" or l:find(" height$") then return "size", q, "h" end
    end
    -- a bare "Color" or "Size" belongs to whatever its heading names
    if hint and hint ~= "" and (l == "color" or l == "colour" or l == "size") and (kind == "color" or kind == "number") then
        local h = hint:lower()
        local family = h:find("text", 1, true) and "text" or h:find("border", 1, true) and "border"
            or h:find("background", 1, true) and "background" or nil
        if family then return family, "", kind == "color" and "color" or "size" end
    end
    if l:find("background", 1, true) then
        local role = kind == "check" and "on" or kind == "number" and "opacity" or kind == "color" and "color" or "texture"
        return "background", q, role
    end
    if l:find("border", 1, true) then
        local role = kind == "check" and "on" or kind == "number" and (l:find("opacity", 1, true) and "opacity" or "size")
            or kind == "color" and "color" or "texture"
        return "border", q, role
    end
    if kind ~= "check" and (l:find("font", 1, true) or l:find("outline", 1, true) or l == "text size" or l == "text color") then
        local role = kind == "number" and "size" or kind == "color" and "color"
            or (l:find("outline", 1, true) and "outline" or "font")
        return "text", q, role
    end
    return nil
end

local PREFIX = {w = "W", h = "H", x = "X", y = "Y"}
local ROLE_ORDER = {unlock = 1, on = 1, font = 2, texture = 2, anchor = 2, outline = 3, w = 4, x = 4, size = 4, h = 5, y = 5, opacity = 6, color = 7, reset = 8}

local function isColumnLabel(widget)
    if widget.isColumnLabel then return true end
    if widget._parts or widget.isHeader or widget.isButton or widget.editBox then return false end
    local f = widget.frame
    return widget.label ~= nil and f and f.GetObjectType and f:GetObjectType() == "Frame"
        and (f:GetHeight() or 99) <= 24 and widget.label.GetText ~= nil
end

local function widgetClass(widget)
    if widget.isHeader then return "header" end
    if isColumnLabel(widget) then return "collabel" end
    local p = widget._parts
    if p then
        if p.kind == "check" then return "check" end
        if p.kind == "labelbutton" then return "button" end
        return "control"
    end
    if widget.isButton then return "button" end
    return "raw"
end

-- The font, outline, texture, background and border of a display come from
-- the Bar & Text Settings page. A page only shows its own when its "Own font
-- and style" switch is on. Sizes and the feature's own colours are not
-- shared; they stay on the page.
function T:IsSharedLook(widget, hint)
    if not widget then return false end
    local family, _, role = familyOf(widget, hint)
    if family == "background" or family == "border" then return true end
    if family == "text" and (role == "font" or role == "outline") then return true end
    local p = widget._parts
    if p and p.kind == "dropdown" then
        local l = (labelOf(widget) or ""):lower()
        if l:find("texture", 1, true) or l:find("font", 1, true) or l:find("outline", 1, true) then return true end
    end
    return false
end

-- a page that already has its own "Override default ..." switch keeps it
function T:IsLookOverride(widget)
    local p = widget and widget._parts
    if not (p and p.kind == "check") then return false end
    return ((labelOf(widget) or ""):lower():find("override", 1, true)) ~= nil
end

-- =============================================================================
-- T:PlanRows(sourceRows) -> rows
-- sourceRows: the rows as the page's own code placed them (lists of widgets),
-- one section at a time (no headers inside).
-- =============================================================================
function T:PlanRows(sourceRows)
    local groups, order = {}, {}
    local groupOf = {}

    -- a row of column titles ("Health Bar | Power Bar") starts a small table:
    -- the rows after it with one control per column become table rows
    local grid
    local gridOf = {}
    for _, src in ipairs(sourceRows) do
        local allLabels = #src >= 2
        local allControls = true
        for _, widget in ipairs(src) do
            local class = widgetClass(widget)
            if class ~= "collabel" then allLabels = false end
            if class ~= "control" and class ~= "check" then allControls = false end
        end
        if allLabels then
            local texts = {}
            for i, widget in ipairs(src) do texts[i] = widget.label:GetText() or "" end
            local same = grid and grid.n == #src
            if same then
                for i = 1, #src do if grid.texts[i] ~= texts[i] then same = false end end
            end
            if same then
                gridOf[src] = "dup"
            else
                grid = {n = #src, texts = texts}
                gridOf[src] = "head"
            end
        elseif grid and #src == grid.n and allControls then
            gridOf[src] = "row"
        else
            grid = nil
        end
    end

    -- a tick box followed by its own controls ("[x] Essential  [14] [colour]")
    -- is one row, unless the whole row is one known thing (background, border)
    for _, src in ipairs(sourceRows) do
        if not gridOf[src] and #src >= 2 and widgetClass(src[1]) == "check" then
            local led, sameFamily, firstKey = true, true, nil
            for i, widget in ipairs(src) do
                local partKind = widget._parts and widget._parts.kind
                if i > 1 and partKind ~= "number" and partKind ~= "color" then led = false end
                local family, qualifier = familyOf(widget, widget._artHint or src.hint or "")
                local key = family and (family .. ":" .. qualifier) or false
                if i == 1 then firstKey = key elseif key ~= firstKey then sameFamily = false end
                if not key then sameFamily = false end
            end
            if led and not sameFamily then gridOf[src] = "led" end
        end
    end

    for index, src in ipairs(sourceRows) do
        src.prev = sourceRows[index - 1]
        for _, widget in ipairs(gridOf[src] and {} or src) do
            -- remembered, because a shared row may shorten a label ("Reset position" -> "Reset")
            local rawHint = widget._artHint or src.hint or ""
            local hint = cleanHint(rawHint)
            if widget._artFamily == nil then
                local f1, q1, r1 = familyOf(widget, rawHint)
                widget._artFamily = f1 and {f1, q1, r1} or false
            end
            local family, qualifier, role
            if widget._artFamily then family, qualifier, role = unpack(widget._artFamily) end
            if family then
                local base = family .. ":" .. qualifier .. ":" .. hint
                local index = 1
                local key = base .. "#" .. index
                while groups[key] and groups[key].roles[role] do
                    index = index + 1
                    key = base .. "#" .. index
                end
                local group = groups[key]
                if not group then
                    group = {family = family, qualifier = qualifier, hint = hint, inPlace = src.inPlace, roles = {}, items = {}}
                    groups[key] = group
                    order[#order + 1] = group
                end
                group.roles[role] = true
                group.items[#group.items + 1] = {widget = widget, role = role}
                group.lastSrc = src
                groupOf[widget] = group
            end
        end
    end

    -- A lone colour named after a text row ("Cooldown Color" beside "Cooldown
    -- Text") is that text's colour.
    for _, src in ipairs(sourceRows) do
        for _, widget in ipairs(gridOf[src] and {} or src) do
            local p = widget._parts
            if p and p.kind == "color" and not groupOf[widget] then
                local q = qualifierOf((labelOf(widget) or ""):lower())
                if q == "" then
                    -- a bare "Color" right after a text row is that text's colour
                    local last
                    for _, group in ipairs(order) do
                        if group.family == "text" and group.lastSrc and (group.lastSrc == src or group.lastSrc == src.prev) then
                            last = group
                        end
                    end
                    if last and not last.roles.color then
                        last.roles.color = true
                        last.items[#last.items + 1] = {widget = widget, role = "color"}
                        groupOf[widget] = last
                    end
                elseif q ~= "" then
                    local match, count = nil, 0
                    for _, group in ipairs(order) do
                        if group.family == "text" and not group.roles.color and #group.items >= 1 then
                            local name = (group.qualifier .. " " .. group.hint):lower()
                            if group.qualifier == q or name:find(q, 1, true) then
                                match, count = group, count + 1
                            end
                        end
                    end
                    if count == 1 then
                        match.roles.color = true
                        match.items[#match.items + 1] = {widget = widget, role = "color"}
                        groupOf[widget] = match
                    end
                end
            end
        end
    end

    -- One thing to move on the page: its "Unlock" joins the X / Y / Reset row
    -- and the row is simply called "Position".
    do
        local lonely, others, positions = nil, {}, 0
        for _, group in ipairs(order) do
            if group.family == "position" then
                positions = positions + 1
                if #group.items == 1 and group.roles.unlock then
                    lonely = lonely == nil and group or false
                elseif not group.roles.unlock then
                    others[#others + 1] = group
                end
            end
        end
        if lonely and #others == 1 then
            local target = others[1]
            local item = lonely.items[1]
            target.items[#target.items + 1] = item
            target.roles.unlock = true
            groupOf[item.widget] = target
            lonely.items = {}
            positions = positions - 1
        end
        if positions == 1 then
            for _, group in ipairs(order) do
                if group.family == "position" then group.hint = "" end
            end
        end
    end

    local rows = {}
    for _, src in ipairs(sourceRows) do
        local rest = {}
        local mode = gridOf[src]
        if mode == "head" then
            rows[#rows + 1] = {kind = "gridhead", items = src}
        elseif mode == "dup" then
            rows[#rows + 1] = {kind = "hidden", items = src}
        elseif mode == "row" then
            rows[#rows + 1] = {kind = "gridrow", items = src, label = labelOf(src[1]) or ""}
        elseif mode == "led" then
            rows[#rows + 1] = {kind = "led", items = src}
        end
        for _, widget in ipairs(mode and {} or src) do
            local group = groupOf[widget]
            if group and #group.items >= 2 then
                if not group.emitted then
                    group.emitted = true
                    table.sort(group.items, function(a, b)
                        local oa, ob = ROLE_ORDER[a.role] or 9, ROLE_ORDER[b.role] or 9
                        return oa < ob
                    end)
                    local label = FAMILY_NAME[group.family]
                    if group.qualifier ~= "" then
                        label = group.qualifier:gsub("^%l", string.upper) .. " " .. label:lower()
                    elseif group.hint ~= "" and not group.inPlace then
                        -- several of the same kind on one page: say which one
                        local named = group.hint:lower():find(label:lower(), 1, true)
                        label = group.hint .. ((group.family == "position" or named) and "" or (" " .. label:lower()))
                    end
                    rows[#rows + 1] = {kind = "composite", label = label, items = group.items, family = group.family}
                end
            else
                rest[#rest + 1] = widget
            end
        end
        if #rest > 0 then
            local allCheck, allButton = true, true
            for _, widget in ipairs(rest) do
                local class = widgetClass(widget)
                if class ~= "check" then allCheck = false end
                if class ~= "button" then allButton = false end
            end
            local controls, buttons = 0, 0
            for _, widget in ipairs(rest) do
                local class = widgetClass(widget)
                if class == "control" then controls = controls + 1 elseif class == "button" then buttons = buttons + 1 end
            end
            if controls == 1 and buttons >= 1 and controls + buttons == #rest and #rest == #src then
                -- a control with the buttons that act on it: one row
                local items, label = {}, ""
                for _, widget in ipairs(rest) do
                    local class = widgetClass(widget)
                    if class == "control" then label = labelOf(widget) or "" end
                    items[#items + 1] = {widget = widget, role = class == "control" and "main" or "action"}
                end
                for index, item in ipairs(items) do item.index = index end
                table.sort(items, function(a, b)
                    local am, bm = a.role == "main", b.role == "main"
                    if am ~= bm then return am end
                    return a.index < b.index
                end)
                rows[#rows + 1] = {kind = "composite", label = label, items = items, family = "mixed"}
            elseif allCheck and #rest > 1 then
                rows[#rows + 1] = {kind = "checks", items = rest, columns = math.max(#src, #rest)}
            elseif allButton and #rest > 1 then
                rows[#rows + 1] = {kind = "buttons", items = rest}
            else
                for _, widget in ipairs(rest) do
                    rows[#rows + 1] = {kind = widgetClass(widget), widget = widget, sourceCount = #src}
                end
            end
        end
    end
    -- a long run of tick boxes is one tidy block, not ragged rows
    local merged, i = {}, 1
    while i <= #rows do
        local j, wide = i, false
        while rows[j] and (rows[j].kind == "checks" or rows[j].kind == "check") do
            if rows[j].kind == "checks" then wide = true end
            j = j + 1
        end
        if j - i >= 3 and wide then
            local items, columns = {}, 2
            for k = i, j - 1 do
                local row = rows[k]
                if row.kind == "checks" then
                    columns = math.max(columns, row.columns or #row.items)
                    for _, widget in ipairs(row.items) do items[#items + 1] = widget end
                else
                    items[#items + 1] = row.widget
                end
            end
            merged[#merged + 1] = {kind = "checks", items = items, columns = columns}
            i = j
        else
            merged[#merged + 1] = rows[i]
            i = i + 1
        end
    end
    return merged
end

local function rowLabel(owner, parent)
    local fs = owner.frame._artRowLabel
    if not fs then
        fs = newFont(owner.frame, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        owner.frame._artRowLabel = fs
    end
    fs:SetTextColor(unpack(c_text()))
    return fs
end

-- The control column: wide enough for a row of several controls, never more
-- than a little over half the row.
function T:RowControlWidth(width)
    return math.floor(math.max(170, math.min(330, (width or 0) * 0.55)))
end

-- =============================================================================
-- T:LayoutRows(parent, rows, x0, y0, width) -> endY
-- Places every widget and leaves its geometry in widget._artGeom = {x, y, w}.
-- =============================================================================
-- Cards: the rows of a section sit on one soft panel, a hairline between
-- them. Drawn with textures on the page itself, so they are always behind
-- the controls and cost no frames.
local CARD_PAD = 12
local ROW_PITCH = 32
local CHECK_PITCH = 26

-- Card colours come from the theme, so the panels sit right on any backdrop:
-- a faint lighter wash on a dark window, a faint darker one on a light
-- window, and the theme's own border colour for the lines when it is one
-- that shows (High Contrast, Midnight, a custom border).
function T:CardColors()
    local bg = P.c_backdrop and P.c_backdrop() or {0.07, 0.07, 0.07}
    local br = P.c_border and P.c_border() or {0, 0, 0}
    local function lum(c) return 0.299 * (c[1] or 0) + 0.587 * (c[2] or 0) + 0.114 * (c[3] or 0) end
    local bgLum, brLum = lum(bg), lum(br)
    local wash = bgLum > 0.5 and 0 or 1
    local colors = {
        fill = {wash, wash, wash, 0.035},
        hover = {wash, wash, wash, 0.05},
        sunk = {1 - wash, 1 - wash, 1 - wash, wash == 1 and 0.25 or 0.06}
    }
    local stands = math.abs(brLum - bgLum)
    if stands > 0.1 then
        local strength = math.min(1, stands)
        colors.line = {br[1], br[2], br[3], 0.22 + 0.28 * strength}
        colors.hair = {br[1], br[2], br[3], 0.10 + 0.14 * strength}
    else
        colors.line = {wash, wash, wash, 0.07}
        colors.hair = {wash, wash, wash, 0.06}
    end
    return colors
end

local function cardPool(parent, key, keep)
    local pools = parent._artCardPools
    if not pools then
        pools = {}
        parent._artCardPools = pools
    end
    local pool = pools[key]
    if not pool then
        pool = {list = {}, used = 0}
        pools[key] = pool
    end
    if not keep then pool.used = 0 end
    return pool
end

local function poolRect(pool, parent, x, y, w, h, r, g, b, a)
    if type(r) == "table" then r, g, b, a = r[1], r[2], r[3], r[4] end
    pool.used = pool.used + 1
    local tex = pool.list[pool.used]
    if not tex then
        tex = parent:CreateTexture(nil, "BACKGROUND")
        pool.list[pool.used] = tex
    end
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    tex:SetSize(math.max(1, w), math.max(1, h))
    tex:SetColorTexture(r, g, b, a)
    tex:Show()
end

local function poolDone(pool)
    for index = pool.used + 1, #pool.list do pool.list[index]:Hide() end
end

function T:HideCards(parent, key)
    local pools = parent and parent._artCardPools
    local pool = pools and pools[key or "rows"]
    if pool then
        pool.used = 0
        poolDone(pool)
    end
end

-- several LayoutRows calls that share one pool: Begin, the calls with
-- append = true, then End
function T:BeginCards(parent, key) cardPool(parent, key) end
function T:EndCards(parent, key) poolDone(cardPool(parent, key, true)) end

-- draws one card (for widgets that lay themselves out)
function T:DrawCard(parent, key, x, y, w, h, separators)
    local pool = cardPool(parent, key or "card")
    local c = T:CardColors()
    poolRect(pool, parent, x, y, w, h, c.fill)
    poolRect(pool, parent, x, y, w, 1, c.line)
    poolRect(pool, parent, x, y + h - 1, w, 1, c.line)
    poolRect(pool, parent, x, y, 1, h, c.line)
    poolRect(pool, parent, x + w - 1, y, 1, h, c.line)
    for _, sy in ipairs(separators or {}) do
        poolRect(pool, parent, x + CARD_PAD, sy, w - 2 * CARD_PAD, 1, c.hair)
    end
    poolDone(pool)
end
T.CARD_PAD = CARD_PAD
T.ROW_PITCH = ROW_PITCH

function T:LayoutRows(parent, rows, x0, y0, width, cardKey, append)
    local pool = cardPool(parent, cardKey or "rows", append)
    local colors = T:CardColors()
    local ix, iw = x0 + CARD_PAD, width - 2 * CARD_PAD
    local ctrlW = T:RowControlWidth(iw)
    local right = ix + iw
    local y = y0
    local card

    local function place(widget, x, yy, w)
        local f = widget.frame
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -yy)
        f:SetWidth(math.max(1, w))
        widget._artGeom = {x = x, y = yy, w = w}
        if f._artRowLabel then f._artRowLabel:Hide() end
        if widget._relayout then widget._relayout() end
    end

    local function openCard()
        if card then return end
        local last = parent._artLastCard
        if append and last and math.abs(last.bottom - y) < 0.5 and last.x == x0 and last.w == width then
            -- continues the card the previous call closed
            y = y - 1
            card = {top = y, seps = {}, joined = true}
        else
            card = {top = y, seps = {}}
        end
    end
    local function closeCard()
        if not card then return end
        local h = y - card.top
        if h > 0 then
            poolRect(pool, parent, x0, card.top, width, h, colors.fill)
            if not card.joined then poolRect(pool, parent, x0, card.top, width, 1, colors.line) end
            poolRect(pool, parent, x0, y - 1, width, 1, colors.line)
            poolRect(pool, parent, x0, card.top, 1, h, colors.line)
            poolRect(pool, parent, x0 + width - 1, card.top, 1, h, colors.line)
            for _, sy in ipairs(card.seps) do
                if sy < y - 1 then poolRect(pool, parent, ix, sy, iw, 1, colors.hair) end
            end
            parent._artLastCard = {bottom = y, x = x0, w = width}
        end
        card = nil
    end
    -- one row done: move down and leave a hairline under it
    local function rowDone(h)
        y = y + h
        card.seps[#card.seps + 1] = y
    end
    local function centre(widget, pitch)
        return (pitch - (widget.frame:GetHeight() or ROW_H)) / 2
    end
    local function nameLabel(owner, text, untilX)
        local fs = rowLabel(owner, parent)
        fs:SetText(text)
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", parent, "TOPLEFT", ix, -(y + ROW_PITCH / 2))
        fs:SetWidth(math.max(1, untilX - ix - 10))
        local own = owner._parts and owner._parts.label
        if own and own.GetTextColor then fs:SetTextColor(own:GetTextColor()) end
        return fs
    end

    for _, row in ipairs(rows) do
        if row.kind == "control" then
            openCard()
            T:SetRowMode(row.widget, "row", ctrlW)
            place(row.widget, ix, y + (ROW_PITCH - ROW_H) / 2, iw)
            rowDone(ROW_PITCH)
        elseif row.kind == "check" then
            openCard()
            row.widget._artHideLabel = nil
            T:SetRowMode(row.widget, "switch", ctrlW)
            place(row.widget, ix, y + centre(row.widget, ROW_PITCH), iw)
            rowDone(ROW_PITCH)
        elseif row.kind == "button" then
            openCard()
            local widget = row.widget
            if widget._parts then T:SetRowMode(widget, "inline", ctrlW) end
            local natural = widget.GetNaturalWidth and widget.GetNaturalWidth() or (inlineWidth(widget) or 120)
            local w = math.min(iw, math.max(140, natural + 24))
            place(widget, ix, y + centre(widget, ROW_PITCH), w)
            rowDone(ROW_PITCH)
        elseif row.kind == "checks" and #row.items <= 2 then
            openCard()
            for _, widget in ipairs(row.items) do
                widget._artHideLabel = nil
                T:SetRowMode(widget, "switch", ctrlW)
                place(widget, ix, y + centre(widget, ROW_PITCH), iw)
                rowDone(ROW_PITCH)
            end
        elseif row.kind == "checks" then
            openCard()
            local columns = math.max(1, math.min(3, row.columns or #row.items))
            local colW = (iw - (columns - 1) * 8) / columns
            local col = 0
            y = y + 4
            for _, widget in ipairs(row.items) do
                widget._artHideLabel = nil
                T:SetRowMode(widget, "row", ctrlW)
                place(widget, ix + col * (colW + 8), y + centre(widget, CHECK_PITCH), colW)
                col = col + 1
                if col >= columns then
                    col = 0
                    y = y + CHECK_PITCH
                end
            end
            if col > 0 then y = y + CHECK_PITCH end
            rowDone(4)
        elseif row.kind == "buttons" then
            openCard()
            local n = #row.items
            local gap = 6
            local share = (iw - (n - 1) * gap) / n
            for i, widget in ipairs(row.items) do
                if widget._parts then T:SetRowMode(widget, "inline", ctrlW) end
                place(widget, ix + (i - 1) * (share + gap), y + centre(widget, ROW_PITCH), share)
            end
            rowDone(ROW_PITCH)
        elseif row.kind == "composite" then
            openCard()
            local first = row.items[1].widget
            local needed = -INLINE_GAP
            for _, item in ipairs(row.items) do
                local widget = item.widget
                widget._artHideLabel = (item.role == "on") or nil
                widget._artPrefixed = PREFIX[item.role] and true or nil
                if row.family == "position" then
                    local short = item.role == "unlock" and (L["Unlock"] or "Unlock")
                        or item.role == "reset" and (L["Reset"] or "Reset") or nil
                    if short and widget.SetLabel then
                        widget._artShortLabel = short
                        widget.SetLabel(short)
                    end
                end
                if row.family == "mixed" then
                    local mainKind = widget._parts and widget._parts.kind
                    item.width = item.role == "main" and (mainKind == "number" and NUM_W
                            or mainKind == "color" and (inlineWidth(widget) or 20) or 170)
                        or (inlineWidth(widget) or buttonWidth(widget))
                end
                needed = needed + (item.width or inlineWidth(widget) or 100) + INLINE_GAP
            end
            -- lists (font, texture) give up width first so the row fits
            local room = iw - 110
            if needed > room then
                local flex = {}
                for _, item in ipairs(row.items) do
                    local kind = item.widget._parts and item.widget._parts.kind
                    if (kind == "dropdown" or kind == "edit") and not item.width then flex[#flex + 1] = item end
                end
                if #flex > 0 then
                    local each = math.max(88, (inlineWidth(flex[1].widget) or 112) - math.ceil((needed - room) / #flex))
                    for _, item in ipairs(flex) do
                        needed = needed - ((inlineWidth(item.widget) or 112) - each)
                        item.width = each
                    end
                end
            end
            local startX = math.max(ix + 96, right - needed)
            local fs = nameLabel(first, row.label, startX)
            local x = startX
            for _, item in ipairs(row.items) do
                local widget = item.widget
                widget._artHideLabel = (item.role == "on") or nil
                T:SetRowMode(widget, "inline", ctrlW)
                if widget.SetPrefix then widget.SetPrefix(PREFIX[item.role]) end
                local w = item.width or inlineWidth(widget) or 100
                if x + w > right + 0.5 and x > startX then
                    y = y + ROW_H + ROW_GAP
                    x = startX
                end
                place(widget, x, y + centre(widget, ROW_PITCH), w)
                x = x + w + INLINE_GAP
            end
            fs:Show()
            rowDone(ROW_PITCH)
        elseif row.kind == "led" then
            openCard()
            local check = row.items[1]
            local needed = -INLINE_GAP
            for i = 2, #row.items do
                local widget = row.items[i]
                widget._artPrefixed = nil
                needed = needed + (inlineWidth(widget) or 100) + INLINE_GAP
            end
            local startX = math.max(ix + 96, right - needed)
            check._artHideLabel = nil
            T:SetRowMode(check, "row", ctrlW)
            place(check, ix, y + centre(check, ROW_PITCH), startX - ix - 10)
            local x = startX
            for i = 2, #row.items do
                local widget = row.items[i]
                T:SetRowMode(widget, "inline", ctrlW)
                if widget.SetPrefix then widget.SetPrefix(nil) end
                local w = inlineWidth(widget) or 100
                place(widget, x, y + centre(widget, ROW_PITCH), w)
                x = x + w + INLINE_GAP
            end
            rowDone(ROW_PITCH)
        elseif row.kind == "hidden" then
            for _, widget in ipairs(row.items) do widget.frame:Hide() end
        elseif row.kind == "gridhead" or row.kind == "gridrow" then
            openCard()
            local n = #row.items
            local gridW = math.min(iw - 110, n * 150 + (n - 1) * 8)
            local gridX = right - gridW
            local cellW = (gridW - (n - 1) * 8) / n
            if row.kind == "gridhead" then
                for i, widget in ipairs(row.items) do
                    widget.label:SetJustifyH("LEFT")
                    pcall(widget.label.SetFont, widget.label, fontPath(), fontSize(), fontOutline())
                    widget.label:SetTextColor(unpack(c_textDim()))
                    widget.frame:SetHeight(18)
                    widget.frame:Show()
                    place(widget, gridX + (i - 1) * (cellW + 8), y + 6, cellW)
                end
                rowDone(28)
            else
                local first = row.items[1]
                for i, widget in ipairs(row.items) do
                    widget._artHideLabel = true
                    T:SetRowMode(widget, "inline", ctrlW)
                    place(widget, gridX + (i - 1) * (cellW + 8), y + centre(widget, ROW_PITCH), cellW)
                end
                local fs = nameLabel(first, (row.label:gsub("^Show ", "")), gridX)
                fs:Show()
                rowDone(ROW_PITCH)
            end
        elseif row.kind == "header" then
            closeCard()
            if y > y0 + 0.5 then y = y + 14 end
            if row.widget.line then row.widget.line:Hide() end
            row.widget.frame:SetHeight(20)
            place(row.widget, x0 + 2, y, width - 2)
            y = y + 24
        else
            -- a widget that draws itself (a list, a table, an editor)
            closeCard()
            if y > y0 + 0.5 then y = y + 8 end
            local widget = row.widget
            place(widget, row.x or x0, y, row.w or width)
            y = y + widget.frame:GetHeight() + 8
        end
    end
    closeCard()
    if not append then poolDone(pool) end
    return y
end

function T:IsRowManaged(widget)
    return widgetClass(widget) ~= "raw"
end
