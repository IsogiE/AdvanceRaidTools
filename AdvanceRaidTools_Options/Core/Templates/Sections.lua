local E, L = unpack(ART)
local T = E.Templates

-- =============================================================================
-- Page layout for pages drawn by hand (T:PlaceRow / T:PlaceFull).
--
-- The page's own code decides what is on the page. This file decides where:
-- every placed widget is recorded and the whole page is laid out as one
-- column of rows, in a fixed order:
--
--     what the feature does (its own sections, as written)
--     Look      (every font / colour / size / background / border control)
--     Position  (move, offsets, anchor, layer, reset)
--
-- Settings files start this through T:CollapsibleSections.
-- =============================================================================

function T:RecordSectionPlacement(parent, widget, y)
    local owner = parent
    while owner do
        local context = owner.artSectionContext
        if context then
            if not context.released then context:Record(parent, widget, y) end
            return
        end
        owner = owner:GetParent()
    end
end

function T:CollapsibleSections(host, opts)
    opts = opts or {}
    local nodes, nodeOrder, byFrame = {}, {}, {}
    local context = {root = host}
    local serial = 0
    host.artSectionContext = context

    function context:Record(parent, widget, y)
        local node = nodes[parent]
        if not node then
            local depth, ancestor = 0, parent
            while ancestor and ancestor ~= host do depth = depth + 1; ancestor = ancestor:GetParent() end
            node = {parent = parent, records = {}, depth = depth}
            nodes[parent] = node
            nodeOrder[#nodeOrder + 1] = node
        end
        local record = byFrame[widget.frame]
        if not record then
            serial = serial + 1
            record = {widget = widget, frame = widget.frame, serial = serial}
            byFrame[widget.frame] = record
            node.records[#node.records + 1] = record
        end
        local point = {widget.frame:GetPoint(1)}
        record.origY = y
        record.origX = tonumber(point[4]) or 0
        record.origW = widget.frame:GetWidth() or 0
    end

    local function setHidden(record, hidden)
        if hidden then
            if not record.hiddenBySection then record.wasShown = record.frame:IsShown() end
            record.hiddenBySection = true
            record.frame:Hide()
            if record.frame._artRowLabel then record.frame._artRowLabel:Hide() end
        elseif record.hiddenBySection then
            record.hiddenBySection = nil
            record.frame:SetShown(record.wasShown)
        end
    end

    local function shownByPage(record)
        if record.hiddenBySection then return record.wasShown and true or false end
        return record.frame:IsShown() and true or false
    end

    local function kindOfWidget(widget)
        if widget._artLook then return widget._artKind or "look" end
        if widget._artDescription then return "desc" end
        return "main"
    end

    local function syntheticHeader(node, key, text)
        node.synth = node.synth or {}
        local record = node.synth[key]
        if not record then
            local widget = T:Header(node.parent, {text = text})
            widget._artLook = nil
            serial = serial + 1
            record = {widget = widget, frame = widget.frame, serial = serial, synthetic = true}
            node.synth[key] = record
        end
        return record
    end

    local function layoutNode(node)
        -- keep only what still lives on this page
        local records = {}
        local manual = false
        for _, record in ipairs(node.records) do
            if record.frame:GetParent() == node.parent then
                records[#records + 1] = record
                if record.widget.isHeader and record.widget.IsCollapsible() then manual = true end
            else
                byFrame[record.frame] = nil
            end
        end
        node.records = records
        if manual or #records == 0 then return end

        table.sort(records, function(a, b)
            if a.origY ~= b.origY then return a.origY < b.origY end
            if a.origX ~= b.origX then return a.origX < b.origX end
            return a.serial < b.serial
        end)

        local x0, right, top = math.huge, 0, math.huge
        for _, record in ipairs(records) do
            x0 = math.min(x0, record.origX)
            right = math.max(right, record.origX + record.origW)
            top = math.min(top, record.origY)
        end
        local width = math.max(120, right - x0)
        -- a block that sits inside another widget fills that block exactly
        if node.parent._artRowsFill then
            x0, width = 0, math.max(120, node.parent:GetWidth() or width)
        end

        -- rows as the page's code placed them
        local sourceRows = {}
        for _, record in ipairs(records) do
            local last = sourceRows[#sourceRows]
            if last and last.y == record.origY and not record.widget.isHeader and not last.isHeader then
                last[#last + 1] = record
            else
                sourceRows[#sourceRows + 1] = {record, y = record.origY, isHeader = record.widget.isHeader}
            end
        end

        local regroup = opts.reflow ~= false
        -- Two things on one page with the same setting ("Scale" for the
        -- button bar, "Scale" for the marker bar): look settings then stay
        -- with the thing they belong to instead of moving to one "Look" list.
        local lookInPlace = false
        -- a list that says where something sits inside its own section
        -- ("Text position: Above / Below" for each marker) is not about
        -- moving the frame, so it stays with its section too
        local stayPut = {}
        if regroup then
            local seen, sectionNow = {}, 0
            local lists = {}
            for _, row in ipairs(sourceRows) do
                if row.isHeader then
                    sectionNow = sectionNow + 1
                else
                    for _, record in ipairs(row) do
                        local kind = kindOfWidget(record.widget)
                        local label = T.RowLabelOf(nil, record.widget)
                        if label and label ~= "" and shownByPage(record) then
                            if kind == "look" then
                                if seen[label] and seen[label] ~= sectionNow then lookInPlace = true end
                                seen[label] = seen[label] or sectionNow
                            elseif kind == "position" and record.widget._parts and record.widget._parts.kind == "dropdown"
                                and not record.widget._artAnchorControl then
                                lists[label] = lists[label] or {}
                                table.insert(lists[label], record)
                            end
                        end
                    end
                end
            end
            for _, list in pairs(lists) do
                if #list >= 2 then
                    for _, record in ipairs(list) do stayPut[record] = true end
                end
            end
        end
        local hidden = {}
        local sections = {{rows = {}}}
        local look, position = {}, {}
        -- this page's own font, outline, texture, background and border
        -- only show while its switch is on
        local sharedHidden, sharedSeen = false, false
        if regroup and opts.sharedLook ~= false then
            local override = false
            for _, row in ipairs(sourceRows) do
                if not row.isHeader then
                    for _, record in ipairs(row) do
                        if shownByPage(record) then
                            if T:IsLookOverride(record.widget) then override = true end
                            if kindOfWidget(record.widget) ~= "desc" and T:IsSharedLook(record.widget) then sharedSeen = true end
                        end
                    end
                end
            end
            if override then sharedSeen = false end
            node.ownLook = node.ownLook or (node.parent == context.root and opts.state) or {}
            sharedHidden = sharedSeen and not node.ownLook.ownLook
        end
        local titleSeen = false
        local underPosition = false
        local hint = ""
        local GENERIC = {position = true, look = true, font = true, background = true, border = true, display = true,
            appearance = true, color = true, colors = true, text = true, visuals = true, settings = true, general = true}
        for _, row in ipairs(sourceRows) do
            if row.isHeader then
                local record = row[1]
                local isTitle = opts.hideTitle and node.parent == context.root and not titleSeen
                titleSeen = true
                if isTitle then
                    hidden[record] = true
                    underPosition = false
                    hint = ""
                else
                    local text = record.widget.GetText and record.widget.GetText() or ""
                    hint = GENERIC[text:lower()] and "" or text
                    underPosition = regroup and T:LookKind(text, true) == "position"
                    sections[#sections + 1] = {header = record, rows = {}}
                end
            else
                local keep, lk, ps = {hint = hint, inPlace = true}, {hint = hint}, {hint = hint}
                -- a tick box followed by its own controls stays one row
                local led = #row >= 2 and kindOfWidget(row[1].widget) == "main"
                    and row[1].widget._parts and row[1].widget._parts.kind == "check"
                if led then
                    for index = 2, #row do
                        local w = row[index].widget
                        if not (w._parts and (w._parts.kind == "number" or w._parts.kind == "color")) then led = false end
                    end
                end
                -- a shared-look tick box takes the controls beside it along
                local ledShared = led and sharedSeen and T:IsSharedLook(row[1].widget, hint)
                for _, record in ipairs(row) do
                    if not shownByPage(record) then
                        -- the page hid it itself; it takes no room
                    else
                        local kind = kindOfWidget(record.widget)
                        if kind == "desc" then
                            hidden[record] = true
                        elseif sharedHidden and (ledShared or T:IsSharedLook(record.widget, hint)) then
                            hidden[record] = true
                        elseif not regroup or led or stayPut[record] then
                            keep[#keep + 1] = record
                        elseif kind == "position" or (underPosition and kind == "main") then
                            ps[#ps + 1] = record
                        elseif kind == "look" and not lookInPlace then
                            lk[#lk + 1] = record
                        else
                            keep[#keep + 1] = record
                        end
                    end
                end
                local current = sections[#sections]
                if #keep > 0 then current.rows[#current.rows + 1] = keep end
                if #lk > 0 then look[#look + 1] = lk end
                if #ps > 0 then position[#position + 1] = ps end
            end
        end

        local function widgetsOf(rowList)
            local out = {}
            for _, row in ipairs(rowList) do
                local list = {}
                for _, record in ipairs(row) do list[#list + 1] = record.widget end
                list.hint = row.hint
                list.inPlace = row.inPlace
                out[#out + 1] = list
            end
            return out
        end

        local plan = {}
        local function addSection(header, rowList)
            if #rowList == 0 then
                if header then hidden[header] = true end
                return
            end
            local planned = T:PlanRows(widgetsOf(rowList))
            -- a section that is one row needs no heading: the row takes its name
            if header and not header.synthetic and #planned == 1 and planned[1].kind == "composite"
                and planned[1].family ~= "mixed" and planned[1].family ~= "position" then
                local text = header.widget.GetText and header.widget.GetText() or ""
                if text ~= "" then
                    planned[1].label = text
                    hidden[header] = true
                    header = nil
                end
            end
            if header then plan[#plan + 1] = {kind = "header", widget = header.widget} end
            for _, row in ipairs(planned) do
                if row.kind == "raw" then
                    local record = byFrame[row.widget.frame]
                    if record then row.x, row.w = record.origX, record.origW end
                end
                plan[#plan + 1] = row
            end
        end
        for _, section in ipairs(sections) do addSection(section.header, section.rows) end
        local used = {}
        local function addSynthetic(key, text, rowList)
            if #rowList == 0 then return end
            local header = syntheticHeader(node, key, text)
            used[header] = true
            addSection(header, rowList)
        end
        if sharedSeen then
            node.synth = node.synth or {}
            local record = node.synth.ownLook
            if not record then
                local state = node.ownLook
                local widget = T:Checkbox(node.parent, {
                    text = L["OwnLook"] or "Own font and style",
                    tooltip = {title = L["OwnLook"] or "Own font and style", desc = L["OwnLookDesc"]},
                    get = function() return state.ownLook and true or false end,
                    onChange = function(_, value)
                        state.ownLook = value and true or false
                        context:Apply()
                        if opts.onChanged then opts.onChanged() end
                    end
                })
                serial = serial + 1
                record = {widget = widget, frame = widget.frame, serial = serial, synthetic = true}
                node.synth.ownLook = record
            end
            used[record] = true
            table.insert(look, 1, {record, hint = ""})
        end
        addSynthetic("look", L["Look"] or "Look", look)
        addSynthetic("position", L["Position"] or "Position", position)
        for _, record in pairs(node.synth or {}) do
            if used[record] then record.frame:Show() else record.frame:Hide() end
        end

        for _, record in ipairs(records) do setHidden(record, hidden[record] and true or false) end
        local endY = T:LayoutRows(node.parent, plan, x0, top, width)
        node.parent:SetHeight(math.max(1, endY + 6))
    end

    function context:Apply()
        if not self.ready or self.released or self.applying then return end
        self.applying = true
        for index = #nodeOrder, 1, -1 do
            local node = nodeOrder[index]
            local ancestor = node.parent
            while ancestor and ancestor ~= host do ancestor = ancestor:GetParent() end
            if not ancestor then
                for _, record in ipairs(node.records) do byFrame[record.frame] = nil end
                nodes[node.parent] = nil
                table.remove(nodeOrder, index)
            end
        end
        -- deepest first, so a nested block has its final height before the
        -- row that holds it is placed
        table.sort(nodeOrder, function(a, b) return a.depth > b.depth end)
        for _, node in ipairs(nodeOrder) do layoutNode(node) end
        self.handle.height = self.root:GetHeight()
        self.applying = nil
    end

    function context:HasSections()
        return false
    end

    function context:SetAll()
    end

    function context:Bind(handle)
        self.handle, self.root, self.ready = handle, handle.frame or host, true
        for _, method in ipairs({"Refresh", "_relayout", "SetHeight"}) do
            local original = handle[method]
            if original then
                handle[method] = function(...)
                    local result = original(...)
                    self:Apply()
                    if method == "Refresh" and opts.refreshLayout and opts.onChanged then opts.onChanged() end
                    return result
                end
            end
        end
        local release = handle.Release
        handle.Release = function(...)
            self.released = true
            if host.artSectionContext == self then host.artSectionContext = nil end
            wipe(nodes); wipe(nodeOrder); wipe(byFrame)
            if release then return release(...) end
        end
        self:Apply()
        return handle
    end

    return context
end
