--[[
crengine computes `line-height: normal` from the font height reported by
FreeType, which includes the line gap the font declares, and puts the whole gap
above the glyphs. For fonts that declare one:

Vertical text: the plugin makes the font behave as if it had no gap, with a
unitless line-height on the root elements equal to the glyph height
((ascender - descender) / units per em). crengine multiplies any line-height
that is not `normal` by the line spacing percent, so the value stays relative
to it; koreader-tategumi adds 55 points to that percent for vertical text whose
line-height is `normal`, and since the root rule makes it explicit, that bonus
is folded into the value.

Horizontal text keeps the font's line spacing, as in stock KOReader. But ruby
text and base have explicit line heights (html5.css), and in a box whose height
is not the font's, glyphs sit half the gap lower than they would without one:
the base drops more than the smaller ruby text, which floats far above it and
makes its line taller. Shrinking the ruby text box by the difference (and the
base box, if the ruby box cannot take it all) puts the ruby where a gap-free
font would. crengine scales these line heights down with the line spacing
percent, never up.

The rules have no !important, so line heights set by the book still win,
exactly as they would with a font without a line gap.
]]

local Event = require("ui/event")
local FT = require("ffi/freetype")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local cre = require("libs/libkoreader-cre")
local logger = require("logger")

local VERTICAL_BONUS = 55 -- crengine (koreader-tategumi) lvrend.cpp
local RUBY_SIZE, RUBY_LINE_HEIGHT = 0.42, 1.6 -- rt in KOReader's html5.css (rb: 1)
local MIN_RUBY_LINE_HEIGHT = 0.1

-- Glyph height and line gap in em, or false when the font declares no gap.
local metrics = {}
local function fontMetrics(face_name)
    if metrics[face_name] == nil then
        metrics[face_name] = false
        local ok, err = pcall(function()
            local file, index = cre.getFontFaceFilenameAndFaceIndex(face_name)
            if not file then return end
            local size = FT.newFaceSize(file, 64, index)
            local face = size.face
            local em = tonumber(face.units_per_EM)
            local content = tonumber(face.ascender) - tonumber(face.descender)
            local gap = tonumber(face.height) - content
            if gap > 0 and content > 0 then
                metrics[face_name] = { height = content / em, gap = gap / em }
            end
            size:done()
        end)
        if not ok then logger.warn("linegap:", face_name, err) end
    end
    return metrics[face_name]
end

local LineGap = WidgetContainer:extend{
    name = "linegap",
    is_doc_only = true,
}

function LineGap:css()
    local font = self.face and fontMetrics(self.face)
    if not font then return "" end
    local percent = self.percent
    if not percent or percent <= 0 then return "" end
    if not self.vertical then
        -- In base em, before crengine's scaling.
        local excess = (1 - RUBY_SIZE) * font.gap * 100 / math.min(percent, 100)
        local rt = math.max(RUBY_LINE_HEIGHT - excess / RUBY_SIZE, MIN_RUBY_LINE_HEIGHT)
        local rb = 1 - excess + (RUBY_LINE_HEIGHT - rt) * RUBY_SIZE
        local css = string.format("\nrt, rubyBox[T=rt] { line-height: %.6f; }\n", rt)
        if rb < 0.9999 then
            css = css .. string.format("rb, rubyBox[T=rb] { line-height: %.6f; }\n", math.max(rb, 0))
        end
        return css
    end
    return string.format("\nhtml, body { line-height: %.6f; }\n",
        font.height * (percent + VERTICAL_BONUS) / percent)
end

function LineGap:reapply()
    local css = self:css()
    if self.styled and css ~= self.applied then
        self.applied = css
        self.ui.document._document:setStyleSheet(self.stylesheet, (self.appended or "") .. css)
        return true
    end
end

function LineGap:isVertical()
    return self.ui.doc_settings:isTrue("vertical_reading") or self.content_vertical or false
end

-- Hooks go on the document instance: plugins are created after the document,
-- but before the reader modules apply the book's settings, so the first
-- render already uses the corrected line height.
function LineGap:init()
    local doc = self.ui.document
    if not doc or doc.provider ~= "crengine" then return end
    local plugin = self

    local setStyleSheet = doc.setStyleSheet
    doc.setStyleSheet = function(this, file, appended)
        plugin.styled = true
        plugin.stylesheet, plugin.appended = file, appended
        plugin.vertical = plugin:isVertical()
        plugin.applied = plugin:css()
        return setStyleSheet(this, file, (appended or "") .. plugin.applied)
    end

    local setFontFace = doc.setFontFace
    doc.setFontFace = function(this, face, ...)
        plugin.face = face or plugin.face
        local ret = setFontFace(this, face, ...)
        plugin:reapply()
        return ret
    end

    local setInterlineSpacePercent = doc.setInterlineSpacePercent
    doc.setInterlineSpacePercent = function(this, percent)
        plugin.percent = percent
        local ret = setInterlineSpacePercent(this, percent)
        plugin:reapply()
        return ret
    end
end

-- Books written in vertical text are only known to be vertical once rendered.
function LineGap:onReaderReady()
    local doc = self.ui.document
    if self.vertical or not doc.hasVerticalContent then return end
    if doc:hasVerticalContent() then
        self.content_vertical = true
        self.vertical = true
        if self:reapply() then
            self.ui:handleEvent(Event:new("UpdatePos"))
        end
    end
end

return LineGap
