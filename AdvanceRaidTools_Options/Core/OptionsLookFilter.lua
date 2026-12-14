local E, L = unpack(ART)
local T = E.Templates

-- Tags every control as a look control (fonts, colours, sizes, background,
-- border...) or a position control (move, offsets, strata) by its label, so
-- the page layout can put them under "Look" and "Position".
local LOOK_WORDS = {
    "font", "outline", "color", "colour", "opacity", "alpha", "background", "border", "texture",
    "width", "height", "scale", "size", "spacing", "shadow", "justify", "alignment", "thickness",
    "bar style", "icon zoom", "appearance", "visual"
}
local POSITION_WORDS = {"x offset", "y offset", "offset x", "offset y", "x-offset", "y-offset", "unlock", "position", "anchor", "strata", "grow"}

local function labelText(opts)
    if type(opts) ~= "table" then return nil end
    local label = opts.label or opts.text or opts.title
    if type(label) == "function" then
        local ok, v = pcall(label)
        label = ok and v or nil
    end
    return type(label) == "string" and label or nil
end

-- "position", "look" or nil
function T:LookKind(text, isHeader)
    if type(text) ~= "string" then return nil end
    local lower = text:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    for _, word in ipairs(POSITION_WORDS) do
        if lower:find(word, 1, true) then return "position" end
    end
    if isHeader and (lower:find(" text$") or lower == "text" or lower == "display" or lower == "colors") then return "look" end
    for _, word in ipairs(LOOK_WORDS) do
        if lower:find(word, 1, true) then return "look" end
    end
    return nil
end

function T:IsLookLabel(text, isHeader)
    return T:LookKind(text, isHeader) ~= nil
end

for _, name in ipairs({"Checkbox", "Slider", "Dropdown", "ColorSwatch", "NumericStepper", "Button", "LabelAlignedButton", "Header", "PositionSectionWidget"}) do
    local original = T[name]
    if original then
        T[name] = function(self, parent, opts, ...)
            local widget = original(self, parent, opts, ...)
            if widget then
                local kind = name == "PositionSectionWidget" and "position" or T:LookKind(labelText(opts), name == "Header")
                if kind then
                    widget._artLook = true
                    widget._artKind = kind
                end
            end
            return widget
        end
    end
end

local originalDescription = T.Description
T.Description = function(self, parent, opts, ...)
    local widget = originalDescription(self, parent, opts, ...)
    -- Explanatory text is not drawn. Text that reports something is:
    -- opts.keep, a text function, or an empty state ("No presets yet").
    local text = opts and opts.text
    local status = type(text) == "function"
        or (type(text) == "string" and (text == L["LoadModule"] or text:find("^No ") ~= nil))
    if widget then
        if (opts and opts.keep) or status then
            widget._artText = true
        else
            widget._artDescription = true
        end
    end
    return widget
end


local originalStatusLine = T.StatusLine
if originalStatusLine then
    T.StatusLine = function(self, parent, opts, ...)
        local widget = originalStatusLine(self, parent, opts, ...)
        if widget then
            widget._artText = true
            widget._artTextInset = (opts and opts.padding) or 4
        end
        return widget
    end
end

-- Rows space themselves, so spacers are not drawn.
local originalSpacer = T.Spacer
if originalSpacer then
    T.Spacer = function(self, parent, opts, ...)
        local widget = originalSpacer(self, parent, opts, ...)
        if widget then widget._artDescription = true end
        return widget
    end
end
