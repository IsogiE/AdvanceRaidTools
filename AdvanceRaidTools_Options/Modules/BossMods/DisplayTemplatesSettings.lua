local E, L = unpack(ART)
local CreateFrame, C_Timer, hooksecurefunc = E:DiagnosticBindings("AdvanceRaidTools_Options/Modules/BossMods/DisplayTemplatesSettings")
local T = E.Templates
local BossMods = E:GetModule("BossMods")
local Displays = BossMods.DisplayTemplates
local GAP = 6

local function controls(parent)
    local tracker = T:MakeTracker()
    local width = parent:GetWidth()
    local ui = {tracker = tracker, y = 0, rows = {}}
    function ui:full(widget, opts)
        tracker.track(widget)
        self.rows[#self.rows + 1] = {full = widget, opts = opts}
        self.y = self.y + T:PlaceFull(parent, widget, self.y, width, opts) + GAP
    end
    function ui:row(widgets)
        for _, widget in ipairs(widgets) do tracker.track(widget) end
        self.rows[#self.rows + 1] = {widgets = widgets}
        self.y = self.y + T:PlaceRow(parent, widgets, self.y, width) + GAP
    end
    function ui:header(text) self:full(T:Header(parent, {text = text})) end
    function ui:layout()
        self.y = 0
        for _, row in ipairs(self.rows) do
            local height = row.full and T:PlaceFull(parent, row.full, self.y, parent:GetWidth(), row.opts)
                or T:PlaceRow(parent, row.widgets, self.y, parent:GetWidth())
            self.y = self.y + height + GAP
        end
        parent:SetHeight(self.y)
    end
    return ui
end

local function buildTemplates(host)
    local parent = CreateFrame("Frame", nil, host)
    parent:SetWidth(host:GetWidth())
    local ui = controls(parent)
    local moveButton = T:Button(parent, {
        text = L["BossMods_MoveAnchors"], width = 160, disabled = InCombatLockdown,
        onClick = function()
            if Displays:AreMoversShown() then
                Displays:HideMovers()
            else
                Displays:HidePreviews()
                for _, category in ipairs(Displays.templateOrder) do Displays:ShowMover(category) end
            end
            ui.tracker.refresh()
        end
    })
    local refreshMoveButton = moveButton.Refresh
    moveButton.Refresh = function()
        refreshMoveButton()
        moveButton.SetLabel(Displays:AreMoversShown() and L["BossMods_LockAnchors"] or L["BossMods_MoveAnchors"])
    end
    local previewButton = T:Button(parent, {
        text = L["Preview"], width = 160, disabled = InCombatLockdown,
        tooltip = L["BossMods_RaidAnchorsPreviewTooltip"],
        onClick = function()
            if Displays.previewActive then Displays:HidePreviews()
            else Displays:ShowPreviews() end
        end
    })
    local refreshPreviewButton = previewButton.Refresh
    previewButton.Refresh = function()
        refreshPreviewButton()
        previewButton.SetLabel(Displays.previewActive and L["HidePreview"] or L["Preview"])
    end
    ui:row({
        moveButton, previewButton,
        T:Button(parent, {
            text = L["BossMods_ResetAllPositions"], width = 160, disabled = InCombatLockdown,
            tooltip = L["BossMods_ResetAllPositionsTooltip"],
            confirm = L["BossMods_ResetAllPositionsConfirm"],
            confirmTitle = L["BossMods_ResetAllPositions"],
            onClick = function() Displays:ResetPositions(); ui.tracker.refresh() end
        })
    })
    -- every shared display in one table: where it is and how it stacks
    local tableRows = {}
    for _, category in ipairs(Displays.templateOrder) do
        local key = category
        local template = Displays.templates[key]
        local function position()
            local pos = Displays:GetSettings(key)
            return {point = pos.point, x = pos.x, y = pos.y}
        end
        local cells = {
            x = {
                get = function() return math.floor((position().x or 0) + 0.5) end,
                set = function(value)
                    local pos = position()
                    Displays:SetGroupPosition(key, {point = pos.point or "CENTER", x = math.floor(value), y = pos.y or 0})
                end
            },
            y = {
                get = function() return math.floor((position().y or 0) + 0.5) end,
                set = function(value)
                    local pos = position()
                    Displays:SetGroupPosition(key, {point = pos.point or "CENTER", x = pos.x or 0, y = math.floor(value)})
                end
            },
            reset = {
                text = L["Reset"] or "Reset",
                confirm = L["BossMods_ResetAnchorPositionConfirm"]:format(template.label),
                confirmTitle = L["ResetPosition"],
                onClick = function() Displays:ResetGroupPosition(key) end
            }
        }
        if template.stack then
            cells.growth = {
                values = {DOWN = L["Down"], UP = L["Up"], LEFT = L["Left"], RIGHT = L["Right"]},
                sorting = {"DOWN", "UP", "LEFT", "RIGHT"},
                get = function() return Displays:GetSettings(key).growth end,
                set = function(value) Displays:GetSettings(key).growth = value; Displays:Layout(key) end
            }
            cells.spacing = {
                min = 0, max = 150,
                get = function() return Displays:GetSettings(key).spacing end,
                set = function(value)
                    Displays:GetSettings(key).spacing = math.max(0, math.min(150, value))
                    Displays:Layout(key)
                end
            }
        end
        tableRows[#tableRows + 1] = {key = key, name = template.label, cells = cells}
    end
    ui:full(T:SettingsTable(parent, {
        nameTitle = L["Anchor"] or "Anchor",
        columns = {
            {key = "x", title = "X", kind = "number", width = 78},
            {key = "y", title = "Y", kind = "number", width = 78},
            {key = "growth", title = L["Stack"] or "Stack", kind = "dropdown", width = 92},
            {key = "spacing", title = L["Spacing"], kind = "number", width = 78},
            {key = "reset", title = "", kind = "button", width = 58}
        },
        rows = tableRows,
        disabled = InCombatLockdown,
        onChanged = function() ui.tracker.refresh() end
    }), {padX = 0})
    parent:SetHeight(ui.y)
    parent:HookScript("OnHide", function() Displays:HideMovers(); Displays:HidePreviews() end)
    -- anchors only unlock from the button above, never by opening the page
    local callbacks = E:NewCallbackHandle()
    callbacks:RegisterMessage("ART_DISPLAY_POSITION_CHANGED", ui.tracker.refresh)
    callbacks:RegisterMessage("ART_DISPLAY_ANCHORS_CHANGED", ui.tracker.refresh)
    callbacks:RegisterEvent("PLAYER_REGEN_DISABLED", ui.tracker.refresh)
    callbacks:RegisterEvent("PLAYER_REGEN_ENABLED", ui.tracker.refresh)
    local handle = {frame = parent, height = ui.y, Refresh = ui.tracker.refresh}
    handle._relayout = function() ui:layout(); handle.height = ui.y end
    handle.Release = function()
        callbacks:UnregisterAllMessages()
        callbacks:UnregisterAllEvents()
        Displays:HideMovers()
        Displays:HidePreviews()
        ui.tracker.release()
        parent:Hide()
        parent:SetParent(nil)
    end
    return handle
end

BossMods:RegisterBossSettingsBuilder("DisplayTemplates", buildTemplates)
