local E, L = unpack(ART)
local T = E.Templates
local P = E.TemplatePrivate

-- =============================================================================
-- T:SettingsTable — many things with the same few settings, all on screen at
-- once: one row per thing, one column per setting.
--
-- opts:
--   nameTitle  text above the names column
--   columns    { {key, title, kind, width, bulk}, ... }
--              kind = "check" | "color" | "number" | "dropdown" | "button"
--              bulk = true: clicking the column title turns the column on/off
--   rows       { {key, name, cells = {[columnKey] = {...}}}, ... }
--              a cell is the options table of its control (get/set, values,
--              min/max, text/onClick ...); no cell = nothing in that column
--   expanded   function() -> key of the open row (or nil)
--   onRowClick function(key): the row was clicked (rows get an arrow)
--   disabled   function() -> bool
--   onChanged  function(): something in the table changed
--
-- Returns a widget: frame, height, fullWidth, Refresh, _relayout,
-- detailHost (a frame under the open row for that row's own settings).
-- =============================================================================

local c_textDim, c_text, c_accent = P.c_textDim, P.c_text, P.c_accent
local newFont, evalMaybeFn = P.newFont, P.evalMaybeFn

local HEAD_H = 26
local ROW_H = 30
local PAD = 12
local COL_GAP = 8
local ARROW_W = 14
local DEFAULT_W = {check = 44, color = 44, number = 78, dropdown = 110, button = 64}

function T:SettingsTable(parent, opts)
    opts = opts or {}
    local columns = opts.columns or {}
    local rows = opts.rows or {}
    local clickable = type(opts.onRowClick) == "function"
    local isDisabled = function() return evalMaybeFn(opts.disabled) and true or false end

    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(HEAD_H + #rows * ROW_H)

    local controls = {}
    local function changed(rowKey, columnKey)
        if opts.onChanged then opts.onChanged(rowKey, columnKey) end
    end

    -- column titles
    local nameTitle = newFont(frame, 0)
    nameTitle:SetTextColor(unpack(c_textDim()))
    nameTitle:SetJustifyH("LEFT")
    nameTitle:SetText(opts.nameTitle or "")

    local heads = {}
    for index, column in ipairs(columns) do
        local head = CreateFrame("Button", nil, frame)
        head:SetHeight(HEAD_H)
        local fs = newFont(head, 0)
        fs:SetAllPoints()
        fs:SetJustifyH("CENTER")
        fs:SetTextColor(unpack(c_textDim()))
        fs:SetText(column.title or "")
        head._fs = fs
        if column.bulk then
            head:SetScript("OnEnter", function() fs:SetTextColor(unpack(c_accent())) end)
            head:SetScript("OnLeave", function() fs:SetTextColor(unpack(c_textDim())) end)
            head:SetScript("OnClick", function()
                if isDisabled() then return end
                local allOn = true
                for _, row in ipairs(rows) do
                    local cell = row.cells and row.cells[column.key]
                    if cell and not cell.get() then allOn = false break end
                end
                for _, row in ipairs(rows) do
                    local cell = row.cells and row.cells[column.key]
                    if cell then cell.set(not allOn) end
                end
                for _, control in ipairs(controls) do
                    if control.Refresh then control.Refresh() end
                end
                changed(nil, column.key)
            end)
            if P.attachTooltip then
                P.attachTooltip(head, {
                    title = column.title,
                    desc = L["Table_BulkHint"] or "Click to turn this on or off for every row."
                }, "ANCHOR_TOP")
            end
        else
            head:EnableMouse(false)
        end
        heads[index] = head
    end

    -- rows
    local rowFrames = {}
    for rowIndex, row in ipairs(rows) do
        local rf = CreateFrame("Button", nil, frame)
        rf:SetHeight(ROW_H)
        rf.key = row.key
        local hover = rf:CreateTexture(nil, "BACKGROUND")
        hover:SetAllPoints()
        hover:SetColorTexture(unpack(T:CardColors().hover))
        hover:Hide()
        rf.hover = hover
        local name = newFont(rf, 0)
        name:SetJustifyH("LEFT")
        name:SetWordWrap(false)
        name:SetTextColor(unpack(c_text()))
        name:SetText(row.name or "")
        rf.name = name
        if clickable then
            local arrow = rf:CreateTexture(nil, "OVERLAY")
            arrow:SetTexture([[Interface\ChatFrame\ChatFrameExpandArrow]])
            arrow:SetDesaturated(true)
            arrow:SetSize(ARROW_W, ARROW_W)
            arrow:SetPoint("RIGHT", rf, "RIGHT", -PAD + 3, 0)
            arrow:SetVertexColor(unpack(c_textDim()))
            rf.arrow = arrow
            rf:SetScript("OnEnter", function() hover:Show() end)
            rf:SetScript("OnLeave", function() hover:Hide() end)
            rf:SetScript("OnClick", function() opts.onRowClick(row.key) end)
            rf._artTableRow = rowIndex
        else
            rf:EnableMouse(false)
        end
        rf.cells = {}
        for colIndex, column in ipairs(columns) do
            local cell = row.cells and row.cells[column.key]
            if cell then
                local kind = column.kind or "check"
                local control
                local disabled = function()
                    return isDisabled() or (cell.disabled and evalMaybeFn(cell.disabled)) or false
                end
                if kind == "check" then
                    control = T:Checkbox(frame, {
                        text = "",
                        get = cell.get,
                        checked = cell.get() and true or false,
                        onChange = function(_, value) cell.set(value) changed(row.key, column.key) end,
                        disabled = disabled,
                        tooltip = cell.tooltip
                    })
                elseif kind == "color" then
                    local r, g, b, a = cell.get()
                    control = T:ColorSwatch(frame, {
                        label = "", hasAlpha = cell.hasAlpha ~= false,
                        r = r, g = g, b = b, a = a,
                        get = cell.get,
                        onChange = function(nr, ng, nb, na) cell.set(nr, ng, nb, na) changed(row.key, column.key) end,
                        disabled = disabled
                    })
                elseif kind == "number" then
                    control = T:NumberBox(frame, {
                        label = "", min = cell.min, max = cell.max, step = cell.step, decimals = cell.decimals,
                        get = cell.get,
                        set = function(value) cell.set(value) changed(row.key, column.key) end,
                        disabled = disabled
                    })
                elseif kind == "dropdown" then
                    control = T:Dropdown(frame, {
                        label = "", values = cell.values, sorting = cell.sorting,
                        get = cell.get,
                        onChange = function(value) cell.set(value) changed(row.key, column.key) end,
                        disabled = disabled
                    })
                elseif kind == "button" then
                    control = T:Button(frame, {
                        text = cell.text or column.title, onClick = function() cell.onClick() changed(row.key, column.key) end,
                        confirm = cell.confirm, confirmTitle = cell.confirmTitle, tooltip = cell.tooltip,
                        disabled = disabled
                    })
                end
                if control then
                    control._artHideLabel = true
                    if control._parts then T:SetRowMode(control, "inline", 0) end
                    control.frame:SetFrameLevel(rf:GetFrameLevel() + 2)
                    rf.cells[colIndex] = control
                    controls[#controls + 1] = control
                end
            end
        end
        rowFrames[rowIndex] = rf
    end

    -- the open row's own settings are drawn in here by the page
    local detailHost = CreateFrame("Frame", nil, frame)
    detailHost:SetHeight(1)
    detailHost:Hide()
    detailHost._artRowsFill = true
    local openBar = frame:CreateTexture(nil, "ARTWORK")
    openBar:SetColorTexture(unpack(c_accent()))
    openBar:Hide()
    if E.RegisterAccentTexture then E:RegisterAccentTexture(openBar) end
    local openFill = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    openFill:SetColorTexture(unpack(T:CardColors().sunk))
    openFill:Hide()

    local laying = false
    local function relayout()
        if laying then return end
        laying = true
        local width = frame:GetWidth() or 0
        if width <= 1 then laying = false return end

        -- columns sit on the right edge, names take the rest
        local colX = {}
        local x = width - PAD - (clickable and (ARROW_W + 4) or 0)
        for index = #columns, 1, -1 do
            local w = columns[index].width or DEFAULT_W[columns[index].kind or "check"] or 44
            x = x - w
            colX[index] = {x = x, w = w}
            x = x - COL_GAP
        end
        local nameRight = x

        nameTitle:ClearAllPoints()
        nameTitle:SetPoint("LEFT", frame, "TOPLEFT", PAD, -HEAD_H / 2)
        nameTitle:SetWidth(math.max(1, nameRight - PAD))
        for index, head in ipairs(heads) do
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", frame, "TOPLEFT", colX[index].x - 4, 0)
            head:SetWidth(colX[index].w + 8)
        end

        local open = opts.expanded and opts.expanded() or nil
        local y = HEAD_H
        local separators = {HEAD_H}
        local openTop, openBottom
        for _, rf in ipairs(rowFrames) do
            rf:ClearAllPoints()
            rf:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -y)
            rf:SetWidth(width - 2)
            rf.name:ClearAllPoints()
            rf.name:SetPoint("LEFT", rf, "LEFT", PAD - 1, 0)
            rf.name:SetWidth(math.max(1, nameRight - PAD))
            for index, control in pairs(rf.cells) do
                local col = colX[index]
                local kind = columns[index].kind or "check"
                local f = control.frame
                f:ClearAllPoints()
                local h = f:GetHeight() or 20
                if kind == "check" or kind == "color" then
                    local bw = (control._parts and control._parts.body and control._parts.body:GetWidth()) or 16
                    f:SetWidth(bw)
                    f:SetPoint("TOPLEFT", frame, "TOPLEFT", col.x + (col.w - bw) / 2, -(y + (ROW_H - h) / 2))
                else
                    f:SetWidth(col.w)
                    f:SetPoint("TOPLEFT", frame, "TOPLEFT", col.x, -(y + (ROW_H - h) / 2))
                end
                if control._relayout then control._relayout() end
            end
            local isOpen = open ~= nil and rf.key == open
            if rf.arrow then
                -- points right when closed, down when open
                rf.arrow:SetRotation(isOpen and -math.pi / 2 or 0)
                rf.arrow:SetVertexColor(unpack(isOpen and c_accent() or c_textDim()))
            end
            if isOpen then
                rf.name:SetTextColor(1, 1, 1)
            else
                rf.name:SetTextColor(unpack(c_text()))
            end
            y = y + ROW_H
            if isOpen then
                openTop = y
                detailHost:ClearAllPoints()
                detailHost:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + 6, -(y + 8))
                detailHost:SetWidth(math.max(1, width - 2 * PAD - 6))
                detailHost:Show()
                y = y + 8 + math.max(1, detailHost:GetHeight() or 1) + 10
                openBottom = y
            end
            separators[#separators + 1] = y
        end
        separators[#separators] = nil
        local themed = T:CardColors()
        openFill:SetColorTexture(unpack(themed.sunk))
        for _, rf in ipairs(rowFrames) do rf.hover:SetColorTexture(unpack(themed.hover)) end
        if openTop then
            openBar:ClearAllPoints()
            openBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -(openTop - ROW_H))
            openBar:SetSize(2, openBottom - openTop + ROW_H)
            openBar:Show()
            openFill:ClearAllPoints()
            openFill:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -openTop)
            openFill:SetSize(width - 2, openBottom - openTop)
            openFill:Show()
        else
            detailHost:Hide()
            openBar:Hide()
            openFill:Hide()
        end
        frame:SetHeight(y)
        T:DrawCard(frame, "table", 0, 0, width, y, separators)
        laying = false
    end

    detailHost:SetScript("OnSizeChanged", function() relayout() end)
    frame:SetScript("OnSizeChanged", function() relayout() end)

    local widget = {
        frame = frame,
        fullWidth = true,
        detailHost = detailHost,
        _relayout = relayout
    }
    widget.height = frame:GetHeight()
    function widget.Refresh()
        for _, control in ipairs(controls) do
            if control.Refresh then control.Refresh() end
        end
        local dim = isDisabled()
        for _, rf in ipairs(rowFrames) do
            if dim then rf.name:SetTextColor(unpack(c_textDim())) end
        end
        relayout()
    end
    function widget.SetDisabled() widget.Refresh() end
    relayout()
    return widget
end
