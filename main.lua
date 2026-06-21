--- HebrewBalatro - Full Hebrew RTL Translation Mod
--- Requires: Steamodded >= 0.9.8, Lovely Injector
--- Author: Hen Hatuka

-- ─── UTF-8 byte-level helpers ─────────────────────────────────────────────────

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

-- ─── BiDi reordering ─────────────────────────────────────────────────────────
-- Used by the Lovely engine/text.lua patch for DynaText (char-by-char rendering).
-- UIElement text goes through love.graphics.newText which uses HarfBuzz via
-- use_native_text=true — HarfBuzz handles BiDi automatically there.

local function is_rtl_cp(cp)
    return cp and ((cp >= 0x0590 and cp <= 0x05FF) or (cp >= 0xFB1D and cp <= 0xFB4F))
end

local function classify(char)
    local cp = utf8_codepoint(char)
    if is_rtl_cp(cp) then return 'rtl' end
    if char == ' ' or char == '\t' or char == '\n' then return 'neutral' end
    return 'ltr'
end

local MIRROR = {['('] = ')', [')'] = '(', ['['] = ']', [']'] = '[', ['{'] = '}', ['}'] = '{'}

local function bidi_reorder(text)
    if type(text) ~= 'string' or text == '' then return text end

    local chars = utf8_split(text)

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
            for j = #r.chars, 1, -1 do
                local c = r.chars[j]
                out[#out + 1] = MIRROR[c] or c
            end
        else
            for j = 1, #r.chars do
                out[#out + 1] = r.chars[j]
            end
        end
    end

    return table.concat(out)
end

-- Global alias used by the Lovely engine/text.lua DynaText patch.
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
        use_native_text = true,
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
