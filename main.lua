--- HebrewBalatro - Full Hebrew Translation Mod
--- Requires: Steamodded >= 0.9.8, Lovely Injector
--- Author: Hen Hatuka

-- ─── UTF-8 helpers ───────────────────────────────────────────────────────────

local function utf8_split(s)
    local out, i, n = {}, 1, #s
    while i <= n do
        local b = s:byte(i)
        local len
        if b < 0x80 then len = 1
        elseif b < 0xC0 then len = 1
        elseif b < 0xE0 then len = 2
        elseif b < 0xF0 then len = 3
        else len = 4 end
        out[#out + 1] = s:sub(i, i + len - 1)
        i = i + len
    end
    return out
end

local function utf8_codepoint(c)
    local b1, b2, b3, b4 = c:byte(1, 4)
    if not b1 then return nil end
    if b1 < 0x80 then return b1 end
    if b1 < 0xE0 then return (b1 - 0xC0) * 0x40 + (b2 - 0x80) end
    if b1 < 0xF0 then return (b1 - 0xE0) * 0x1000 + (b2 - 0x80) * 0x40 + (b3 - 0x80) end
    return (b1 - 0xF0) * 0x40000 + (b2 - 0x80) * 0x1000 + (b3 - 0x80) * 0x40 + (b4 - 0x80)
end

local function has_hebrew(s)
    if type(s) ~= 'string' then return false end
    for i = 1, #s do
        local b = s:byte(i)
        if b == 0xD6 or b == 0xD7 then return true end
    end
    return false
end

-- ─── BiDi pre-reversal ───────────────────────────────────────────────────────
-- LOVE/HarfBuzz applies Unicode BiDi to Hebrew text, displaying it in visual
-- RTL order (reversed from memory). Pre-reversing Hebrew strings cancels out
-- HarfBuzz's reversal so text renders in logical (memory) order — matching
-- what is written in the localization files.

local function is_rtl_cp(cp)
    return cp and ((cp >= 0x0590 and cp <= 0x05FF) or (cp >= 0xFB1D and cp <= 0xFB4F))
end

local function classify(char)
    local cp = utf8_codepoint(char)
    if is_rtl_cp(cp) then return 'rtl' end
    if char == ' ' or char == '\t' or char == '\n' then return 'neutral' end
    return 'ltr'
end

local MIRROR = {['(']=')', [')']='(', ['[']=']', [']']='[', ['{']='}', ['}']='{'}

local function bidi_reorder(text)
    if type(text) ~= 'string' or text == '' then return text end

    -- Preserve leading/trailing spaces so colored-text segment spaces
    -- land in the correct position after HarfBuzz rendering.
    local lead, trail = '', ''
    local s, e = 1, #text
    while s <= e and text:byte(s) == 0x20 do s = s + 1 end
    while e >= s and text:byte(e) == 0x20 do e = e - 1 end
    if s > 1 then lead = text:sub(1, s - 1) end
    if e < #text then trail = text:sub(e + 1) end
    local mid = text:sub(s, e)
    if mid == '' then return text end

    local chars = utf8_split(mid)
    local has_rtl = false
    for i = 1, #chars do
        if is_rtl_cp(utf8_codepoint(chars[i])) then has_rtl = true; break end
    end
    if not has_rtl then return text end

    local runs, cur = {}, nil
    for i = 1, #chars do
        local k = classify(chars[i])
        if not cur or cur.kind ~= k then
            if cur then runs[#runs + 1] = cur end
            cur = {kind = k, chars = {}}
        end
        cur.chars[#cur.chars + 1] = chars[i]
    end
    if cur then runs[#runs + 1] = cur end

    local out = {}
    for i = #runs, 1, -1 do
        local r = runs[i]
        if r.kind == 'rtl' then
            for j = #r.chars, 1, -1 do out[#out + 1] = MIRROR[r.chars[j]] or r.chars[j] end
        else
            for j = 1, #r.chars do out[#out + 1] = r.chars[j] end
        end
    end
    return lead .. table.concat(out) .. trail
end

-- Global alias used by the Lovely engine/text.lua DynaText patch, which
-- renders text character-by-character left-to-right (no HarfBuzz BiDi per
-- glyph). Pre-reordering the whole string there yields correct RTL display.
HebrewBalatro_bidi = bidi_reorder

-- ─── Register Hebrew language ────────────────────────────────────────────────

SMODS.Language({
    key = 'he',
    label = 'עברית',
    loc_key = 'en-us',
    font = {
        file = 'BalatroHebrew.ttf',
        render_scale = 200,
        TEXT_HEIGHT_SCALE = 0.83,
        TEXT_OFFSET = {x = 10, y = -20},
        FONTSCALE = 0.1,
        squish = 1,
        DESCSCALE = 1,
        min_filter = 'nearest',
        mag_filter = 'nearest',
        hinting = 'mono',
    },
})

local function patch_he_lang()
    if G and G.LANGUAGES and G.LANGUAGES['he'] then
        local L = G.LANGUAGES['he']
        L.skip_crt = true
        L.button = 'משוב על תרגום'
    end
end

patch_he_lang()


-- Force Hebrew on every load. The mod is a Hebrew translation — there is
-- no reason to run it in another language.
local _orig_love_load = love.load
love.load = function(...)
    local r = {_orig_love_load and _orig_love_load(...)}
    if G and G.SETTINGS then G.SETTINGS.language = 'he' end
    if G and G.LANGUAGES and G.LANGUAGES['he'] then
        G.LANG = G.LANGUAGES['he']
    end
    patch_he_lang()
    return table.unpack(r)
end

-- ─── Hooks: pre-reverse Hebrew before LOVE renders it ────────────────────────

local _orig_newText = love.graphics.newText
love.graphics.newText = function(font, text, ...)
    if type(text) == 'string' and has_hebrew(text) then
        text = bidi_reorder(text)
    elseif type(text) == 'table' then
        for i = 1, #text do
            if type(text[i]) == 'string' and has_hebrew(text[i]) then
                text[i] = bidi_reorder(text[i])
            end
        end
    end
    return _orig_newText(font, text, ...)
end

local _orig_print = love.graphics.print
love.graphics.print = function(text, ...)
    if type(text) == 'string' and has_hebrew(text) then text = bidi_reorder(text) end
    return _orig_print(text, ...)
end

local _orig_printf = love.graphics.printf
love.graphics.printf = function(text, ...)
    if type(text) == 'string' and has_hebrew(text) then text = bidi_reorder(text) end
    return _orig_printf(text, ...)
end

-- ─── Reverse segment order in multi-part description lines ────────────────────
-- SMODS.localize_box turns one description line into a row of text segments in
-- logical (LTR) order. Each segment is reversed internally by the newText hook,
-- but the segments themselves are still laid out left-to-right. For a Hebrew
-- line — especially one with a colored/fixed element like {C:diamonds}יהלום —
-- this puts the first word on the left. Reverse the segment list so the first
-- logical segment ends up on the right (visual RTL).
local function line_has_hebrew(lines)
    if type(lines) ~= 'table' then return false end
    for _, part in ipairs(lines) do
        if type(part) == 'table' and part.strings then
            for _, sp in ipairs(part.strings) do
                if type(sp) == 'string' and has_hebrew(sp) then return true end
            end
        end
    end
    return false
end

-- Return getter/setter for a localize_box node's text, covering the three node
-- shapes it produces: plain UIT.T, a UIT.C wrapper around a UIT.T, and a UIT.O
-- wrapper around a DynaText.
local function node_text_accessor(node)
    if type(node) ~= 'table' then return nil end
    if node.config and type(node.config.text) == 'string' then
        return function() return node.config.text end,
               function(v) node.config.text = v end
    end
    if node.nodes and node.nodes[1] and node.nodes[1].config then
        local c = node.nodes[1].config
        if type(c.text) == 'string' then
            return function() return c.text end, function(v) c.text = v end
        end
        if c.object and c.object.config and type(c.object.config.string) == 'table'
           and type(c.object.config.string[1]) == 'string' then
            return function() return c.object.config.string[1] end,
                   function(v) c.object.config.string[1] = v end
        end
    end
    return nil
end

-- LOVE lays out each text segment as an independent object and trims the space
-- glyphs that fall on an object's outer edge, so leading/trailing spaces between
-- reversed segments vanish (words touch). Trim every segment's edge spaces and
-- re-insert each real word boundary as an explicit fixed-width spacer column.
local SPACER_W = 0.13

if SMODS and SMODS.localize_box then
    local _orig_localize_box = SMODS.localize_box
    SMODS.localize_box = function(lines, args)
        local final_line = _orig_localize_box(lines, args)
        if type(final_line) ~= 'table' or #final_line < 2 or not line_has_hebrew(lines) then
            return final_line
        end

        local lead, trail = {}, {}
        for i, node in ipairs(final_line) do
            local get, set = node_text_accessor(node)
            if get then
                local t = get()
                lead[i]  = (t:match('^ ') ~= nil)
                trail[i] = (t:match(' $') ~= nil)
                local trimmed = t:gsub('^ +', ''):gsub(' +$', '')
                if trimmed ~= '' then set(trimmed) end
            end
        end

        local rev = {}
        for i = #final_line, 1, -1 do
            rev[#rev + 1] = final_line[i]
            if i > 1 and (trail[i - 1] or lead[i]) then
                rev[#rev + 1] = {n = G.UIT.C, config = {minw = SPACER_W}, nodes = {}}
            end
        end
        return rev
    end
end
