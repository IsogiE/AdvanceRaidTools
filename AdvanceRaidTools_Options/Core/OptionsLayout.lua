local E, L = unpack(ART)

-- Decides what the sidebar looks like. Every module registers its own
-- options; this file groups them into sidebar entries.
--
--   tabs  = other sidebar entries that become tabs of this one
--   qol   = Quality of Life features that become tabs of this one
--   merge = show all tabs on one page, each under its own heading
--   flatten = a module's own tabs become sections of its one page
local LAYOUT = {
    {key = "Home", order = 1},
    {key = "BossMods", order = 10},
    {key = "Notes", order = 20},
    {key = "ReadyCheck", order = 30, label = "ReadyCheckCategory", qol = {"ReadyCheckConsumables", "RaidBuffList"}},
    {key = "RaidGroups", order = 40},
    {key = "Macros", order = 50},
    {key = "GroupTools", order = 60, label = "GroupToolsCategory", tabs = {"InviteTool", "MythicPlusGrouper", "TodoList"}},
    {key = "Nicknames", order = 65, flatten = true},
    {key = "Checks", order = 70, label = "ChecksCategory", tabs = {"AddonChecker", "Currency"}},
    {key = "Extras", order = 80, label = "ExtrasCategory", qol = {"Circle", "Resources", "CDMTweaks", "WhisperSound", "InstanceTracker"}},
    {key = "LootCoin", order = 82},
    {key = "Blessings", order = 84},
    {key = "Logs", order = 90, label = "LogsCategory", tabs = {"EncounterLogs"}, qol = {"Diagnostics"}},
}

-- A module's own tabs become headed sections of its page, because the window
-- has one row of tabs.
local function asTab(group, order)
    local args = {}
    for k, v in pairs(group.args or {}) do
        if type(v) == "table" and v.type == "group" and not v.inline then
            local copy = {}
            for kk, vv in pairs(v) do copy[kk] = vv end
            copy.inline = true
            copy.order = (v.order or 100) + 100
            args[k] = copy
        else
            args[k] = v
        end
    end
    return {
        type = "group",
        name = group.name,
        order = order,
        handler = group.handler,
        args = args
    }
end

local function mergeIntoPage(tabs)
    local args = {}
    for i, tab in ipairs(tabs) do
        local copy = {}
        for k, v in pairs(tab) do copy[k] = v end
        copy.inline = true
        copy.order = i
        args["section" .. i] = copy
    end
    return args
end

-- Every page shows what the feature does first, then its look controls
-- (font, colours, sizes, background, border...) under "Look", then its
-- position controls under "Position". Section headings left with nothing
-- under them are dropped.
local T = E.Templates

local function nameOf(opt)
    local n = opt.name
    if type(n) == "function" then
        local ok, v = pcall(n, {})
        n = ok and v or nil
    end
    return type(n) == "string" and n or nil
end

local probeParent
local function sharedByName(opt)
    local l = (nameOf(opt) or ""):lower()
    if l:find("background", 1, true) or l:find("border", 1, true) then return true end
    return opt.type == "select" and (l:find("font", 1, true) or l:find("outline", 1, true) or l:find("texture", 1, true)) and true or false
end

local function kindOf(key, opt, hint)
    if key == "enabled" or key == "enable" or key == "__enable" then return nil end
    if opt.build then
        if not probeParent then
            probeParent = CreateFrame("Frame", nil, UIParent)
            probeParent:SetSize(600, 400)
            probeParent:Hide()
        end
        local ok, widget = pcall(opt.build, probeParent)
        if not ok or type(widget) ~= "table" then return nil end
        if widget.isHeader then
            if widget.frame then widget.frame:Hide() end
            local ok2, text = pcall(function() return widget.GetText and widget.GetText() end)
            return "header", ok2 and type(text) == "string" and text:gsub("^[%+%-] ", "") or nil
        end
        local kind = widget._artLook and (widget._artKind or "look") or nil
        if not kind and widget._artDescription then kind = "desc" end
        local isCheck = widget._parts and widget._parts.kind == "check" or false
        local simple = widget._parts and (widget._parts.kind == "number" or widget._parts.kind == "color") or false
        -- a column title ("Health Bar" over one column of controls)
        if not kind and widget.label and widget.frame and widget.frame:GetObjectType() == "Frame" then kind = "label" end
        if widget.frame then widget.frame:Hide() end
        local shared = kind ~= "desc" and kind ~= "label" and T:IsSharedLook(widget, hint) or false
        return kind, nil, isCheck, simple, T.RowLabelOf and T.RowLabelOf(nil, widget) or nil, shared, T:IsLookOverride(widget)
    end
    if opt.type == "toggle" then return T:LookKind(nameOf(opt)), nil, true, nil, nil, sharedByName(opt) end
    if opt.type == "color" then return "look", nil, false, true, nil, sharedByName(opt) end
    if opt.type == "range" then return T:LookKind(nameOf(opt)), nil, false, true, nil, sharedByName(opt) end
    if opt.type == "description" then return "desc" end
    if opt.type == "header" then return nil end
    return T:LookKind(nameOf(opt)), nil, nil, nil, nil, sharedByName(opt)
end

local function sortedEntries(args)
    local list = {}
    for key, opt in pairs(args) do
        if type(opt) == "table" then list[#list + 1] = {key = key, opt = opt} end
    end
    table.sort(list, function(a, b)
        local oa, ob = a.opt.order or 100, b.opt.order or 100
        if oa == ob then return tostring(a.key) < tostring(b.key) end
        return oa < ob
    end)
    return list
end

-- drop headings and inline groups that ended up empty
local function prune(args)
    local entries = sortedEntries(args)
    for _, e in ipairs(entries) do
        if e.opt.type == "group" and e.opt.inline and e.opt.args then
            prune(e.opt.args)
            if next(e.opt.args) == nil then
                args[e.key] = nil
            else
                -- a section that opens with its own heading needs no second one
                local first = sortedEntries(e.opt.args)[1]
                if first and (first.opt.type == "header" or first.opt._artIsHeader) and not e.opt._artFixedSection then
                    e.opt.name = ""
                end
            end
        end
    end
    entries = sortedEntries(args)
    for i, e in ipairs(entries) do
        if e.opt.type == "header" or e.opt._artIsHeader then
            local nextEntry = entries[i + 1]
            if not nextEntry or nextEntry.opt.type == "header" or nextEntry.opt._artIsHeader or (nextEntry.opt.type == "group" and nextEntry.opt.inline) then
                args[e.key] = nil
            end
        end
    end
end

-- pages that show their own font and style controls (this session only)
E.OptionsOwnLook = E.OptionsOwnLook or {}
local ownLook = E.OptionsOwnLook

local function regroupPage(page, scope)
    if type(page) ~= "table" or not page.args or page._artRegrouped then return end
    page._artRegrouped = true
    local moved = {look = {}, position = {}}
    local sources = {}
    -- Two things on one page with the same setting ("Width" for the health
    -- bar, "Width" for the power bar): look settings stay with their thing.
    local lookInPlace = false
    -- does this page have font / outline / texture / background / border
    -- controls of its own, and its own override switch?
    local pageShared, pageOverride = false, false
    do
        local seen = {}
        local function scan(args, from)
            for _, e in ipairs(sortedEntries(args)) do
                local opt = e.opt
                if opt.type == "group" and opt.inline and opt.args then
                    scan(opt.args, nameOf(opt) or from)
                elseif opt.type == "header" then
                    from = nameOf(opt) or from
                elseif opt.type ~= "group" then
                    local kind, headerText, _, _, label, shared, override = kindOf(e.key, opt, from)
                    label = label or nameOf(opt)
                    if shared then pageShared = true end
                    if override then pageOverride = true end
                    if kind == "header" then
                        from = headerText or from
                    elseif kind == "look" and label and label ~= "" then
                        if seen[label] and seen[label] ~= (from or "") then lookInPlace = true end
                        seen[label] = seen[label] or (from or "")
                    end
                end
            end
        end
        scan(page.args, nil)
    end
    local function walk(args, from, depth)
        local pending = {}
        -- everything under a "Position" heading is about position
        local underPosition = T:LookKind(from, true) == "position"
        local function finish()
            for _, p in ipairs(pending) do
                if not p.usedMain then args[p.key] = nil end
            end
            pending = {}
        end
        -- A tick box and the controls beside it are one row ("[x] Essential
        -- [14] [colour]"): they stay together where the page put them.
        local entries = sortedEntries(args)
        local probed, stays = {}, {}
        do
            local row, sum = {}, 0
            local function close()
                if #row >= 2 and probed[row[1]].isCheck and not probed[row[1]].kind then
                    local led = true
                    for i = 2, #row do
                        if not probed[row[i]].simple then led = false end
                    end
                    if led then for _, e in ipairs(row) do stays[e] = true end end
                end
                row, sum = {}, 0
            end
            for _, e in ipairs(entries) do
                local opt = e.opt
                if opt.type == "group" or opt.type == "header" then
                    close()
                else
                    local kind, headerText, isCheck, simple, label, shared = kindOf(e.key, opt, from)
                    probed[e] = {kind = kind, headerText = headerText, isCheck = isCheck, simple = simple}
                    if shared and pageShared and not pageOverride and not opt._artSharedLook then
                        -- only shown while this page's "Own font and style" is on
                        opt._artSharedLook = true
                        local before = opt.hidden
                        opt.hidden = function(info)
                            if not ownLook[scope] then return true end
                            if type(before) == "function" then return before(info) end
                            return before
                        end
                    end
                    opt._artProbe = {kind = kind, headerText = headerText, label = label or nameOf(opt)}
                    local num, den
                    if type(opt.width) == "string" then num, den = opt.width:match("^(%d+)%s*/%s*(%d+)$") end
                    local frac = num and tonumber(num) / tonumber(den) or nil
                    if not frac or kind == "header" then
                        close()
                    else
                        if sum + frac > 1.001 then close() end
                        row[#row + 1] = e
                        sum = sum + frac
                    end
                end
            end
            close()
        end
        for _, e in ipairs(entries) do
            local opt = e.opt
            if opt.type == "group" and opt.inline and opt.args then
                finish()
                walk(opt.args, nameOf(opt) or from, depth + 1)
            elseif opt.type == "header" then
                finish()
                from = nameOf(opt) or from
                underPosition = T:LookKind(from, true) == "position"
            elseif opt.type ~= "group" then
                local kind, headerText = probed[e].kind, probed[e].headerText
                if stays[e] then kind = "stay" end
                if kind == "look" and lookInPlace then kind = "stay" end
                if kind == nil and underPosition then kind = "position" end
                if kind == "header" then
                    opt._artIsHeader = true
                    opt._artHeaderText = headerText
                    finish()
                    from = headerText or from
                    underPosition = T:LookKind(from, true) == "position"
                elseif kind == "desc" then
                    -- explanatory text is not drawn
                    args[e.key] = nil
                elseif kind == "label" then
                    pending[#pending + 1] = {key = e.key, opt = opt, copied = {}}
                elseif kind == "look" or kind == "position" then
                    args[e.key] = nil
                    local list = moved[kind]
                    for _, p in ipairs(pending) do
                        if not p.copied[kind] then
                            p.copied[kind] = true
                            local copy = {}
                            for k, v in pairs(p.opt) do copy[k] = v end
                            list[#list + 1] = {key = p.key .. "_" .. kind, opt = copy, from = from or ""}
                        end
                    end
                    list[#list + 1] = {key = e.key, opt = opt, from = from or ""}
                    sources[kind] = sources[kind] or {}
                    sources[kind][from or ""] = true
                else
                    for _, p in ipairs(pending) do p.usedMain = true end
                end
            end
        end
        finish()
    end
    walk(page.args, nil, 0)
    prune(page.args)
    if pageShared and not pageOverride then
        table.insert(moved.look, 1, {key = "__ownlook", from = "", opt = {
            width = "full",
            build = function(parent)
                return T:Checkbox(parent, {
                    text = L["OwnLook"] or "Own font and style",
                    tooltip = {title = L["OwnLook"] or "Own font and style", desc = L["OwnLookDesc"]},
                    get = function() return ownLook[scope] and true or false end,
                    onChange = function(_, value)
                        ownLook[scope] = value and true or false
                        if E.OptionsUI and E.OptionsUI.QueueRefresh then E.OptionsUI:QueueRefresh("current") end
                    end
                })
            end
        }})
    end

    -- A page whose only heading sits at the top, or whose first heading just
    -- repeats the page's name, needs no heading: the sidebar already says it.
    local function dropLeadingHeading()
        local headings, firstKey, firstText = 0, nil, nil
        local function count(args, top)
            for _, e in ipairs(sortedEntries(args)) do
                local opt = e.opt
                if opt.type == "header" or opt._artIsHeader then
                    headings = headings + 1
                    if top and not firstKey then
                        firstKey, firstText = e.key, opt._artHeaderText or nameOf(opt)
                    end
                elseif opt.type == "group" and opt.inline and opt.args then
                    if (nameOf(opt) or "") ~= "" then headings = headings + 1 end
                    count(opt.args, false)
                end
            end
        end
        count(page.args, true)
        if not firstKey then return end
        local pageName = nameOf(page) or ""
        local moving = (#moved.look > 0 and 1 or 0) + (#moved.position > 0 and 1 or 0)
        if (headings == 1 and moving == 0) or (firstText and firstText:lower() == pageName:lower()) then
            page.args[firstKey] = nil
        end
    end
    dropLeadingHeading()
    if #moved.look == 0 and #moved.position == 0 then return end
    local function build(kind, label, order)
        local list = moved[kind]
        if #list == 0 then return end
        local count = 0
        for _ in pairs(sources[kind]) do count = count + 1 end
        -- one section, no headings inside it: a row that would be unclear on
        -- its own is named after the heading it came from ("Timer text")
        local args = {}
        for i, item in ipairs(list) do
            local opt = item.opt
            opt.order = i
            if count > 1 and item.from ~= "" then opt._artHint = item.from end
            args[string.format("k%03d_%s", i, tostring(item.key))] = opt
        end
        page.args["__" .. kind] = {
            type = "group", inline = true, order = order, name = label,
            _artFixedSection = true, args = args
        }
    end
    build("look", L["Look"] or "Look", 9000)
    build("position", L["Position"] or "Position", 9001)
end

local SKIP = {Home = true, BossMods = true, profiles = true}

local function regroupAll(args)
    for cat, group in pairs(args) do
        if type(group) == "table" and group.type == "group" and group.args and not SKIP[cat] then
            if group.childGroups == "tab" then
                for tabKey, tab in pairs(group.args) do
                    if type(tab) == "table" and tab.type == "group" and not tab.inline then
                        regroupPage(tab, cat .. "/" .. tabKey)
                    end
                end
            else
                regroupPage(group, cat)
            end
        end
    end
end

function E:ApplyOptionsLayout(args)
    for _, entry in ipairs(LAYOUT) do
        local tabs = {}
        for _, childKey in ipairs(entry.tabs or {}) do
            local child = args[childKey]
            if child then
                tabs[#tabs + 1] = asTab(child, #tabs + 1)
                args[childKey] = nil
            end
        end
        for _, featureKey in ipairs(entry.qol or {}) do
            local group = E.BuildQoLFeatureGroup and E:BuildQoLFeatureGroup(featureKey)
            if group then
                group.order = #tabs + 1
                tabs[#tabs + 1] = group
            end
        end

        if entry.tabs or entry.qol then
            local name = L[entry.label] or entry.label
            if #tabs == 1 then
                local only = tabs[1]
                args[entry.key] = {type = "group", name = name, order = entry.order, handler = only.handler, args = only.args}
            elseif #tabs > 1 then
                if entry.merge then
                    args[entry.key] = {type = "group", name = name, order = entry.order, args = mergeIntoPage(tabs)}
                else
                    local tabArgs = {}
                    for i, t in ipairs(tabs) do tabArgs["tab" .. i] = t end
                    args[entry.key] = {type = "group", name = name, order = entry.order, childGroups = "tab", args = tabArgs}
                end
            end
        elseif args[entry.key] then
            if entry.flatten and args[entry.key].childGroups == "tab" then
                -- its own tabs become headed sections of one page
                args[entry.key] = asTab(args[entry.key], entry.order)
            end
            args[entry.key].order = entry.order
        end
    end
    regroupAll(args)
end
