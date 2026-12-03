--- HebrewBalatro - Full Hebrew Translation Mod
--- Requires: Steamodded (1.0.0 beta), Lovely Injector
--- Author: Hen Hatuka

local bidi = assert(SMODS.load_file('bidi.lua'))()

-- Used by lovely/patch.toml.
HebrewBalatro = {}

-- ─── Language ────────────────────────────────────────────────────────────────

SMODS.Language({
    key = 'he',
    label = 'עברית',
    loc_key = 'en-us',
    button = 'משוב על תרגום',
    font = {
        file = 'BalatroHebrew.ttf',
        render_scale = 200,
        TEXT_HEIGHT_SCALE = 0.83,
        TEXT_OFFSET = {x = 10, y = -20},
        FONTSCALE = 0.1,
        squish = 1,
        DESCSCALE = 1,
    },
    inject = function(self)
        SMODS.Language.inject(self)
        -- The game draws numbers such as the money counter in its English font,
        -- which has no shekel sign. Fallbacks need the same size: both are 200.
        G.FONTS[1].FONT:setFallbacks(self.font.FONT)
    end,
})

-- Turn Hebrew on at every start: installing the mod is all a player has to do.
-- This file runs inside Game:start_up, right before Steamodded injects languages
-- and localization, so setting it here is enough. (It is too late to hook
-- love.load: that is the function currently running.)
-- 'he' goes in real_language and not in language, because the vanilla game only
-- knows `language`. With the mod removed, the game falls back to its own language.
if G.SETTINGS.language == 'he' then G.SETTINGS.language = 'en-us' end -- saved by versions <= 1.0.13
G.SETTINGS.real_language = 'he'

-- Steamodded stores some texts (deck skin palettes) while it loads, before it
-- reads the localization files of mods. Read ours first.
local mod = SMODS.current_mod
function mod.process_loc_text() SMODS.handle_loc_file(mod.path, mod.id) end

-- Steamodded writes "$" into Gold Card's value instead of using localize('$').
local signed_dollars_ref = SMODS.signed_dollars
function SMODS.signed_dollars(val)
    return (signed_dollars_ref(val):gsub('%$', localize('$')))
end

-- The game builds this placeholder text once, at startup, before Hebrew is loaded.
G.P_BLINDS.bl_ox.collection_loc_vars = function() return {vars = {localize('ph_most_played')}} end

-- ─── Right-to-left text ──────────────────────────────────────────────────────
-- Each string is converted to visual order exactly once, where it is drawn:
--   UIElement (labels, descriptions) -> HebrewBalatro.ui_text
--   DynaText  (animated text)        -> HebrewBalatro.dyna_text
-- Lines made of several elements have to be ordered as a whole:
--   localized lines with coloured segments -> SMODS.localize_box below
--   rows the game builds in English order  -> HebrewBalatro.layout_order
--   ("Cash out: " next to "$5")

local line_is_visual = false

function HebrewBalatro.ui_text(config)
    if config.he_visual then return config.text end
    if config.he_line and config.he_line_source == config.text then return config.he_line end
    return bidi.visual(config.text)
end

function HebrewBalatro.dyna_text(text)
    if line_is_visual then return text end
    return bidi.visual(text)
end

-- Challenge rules pass the blind's internal English name as their value.
local BLIND_SIZE = {Small = 'קטן', Big = 'גדול'}

-- Same string assembly as SMODS.localize_box.
local function part_text(part, args)
    local s = ''
    for _, sub in ipairs(part.strings) do
        local var = type(sub) ~= 'string' and args.vars[tonumber(sub[1])]
        s = s .. (type(sub) == 'string' and sub or BLIND_SIZE[var] or format_ui_value(var) or 'ERROR')
    end
    return s
end

local localize_box_ref = SMODS.localize_box
function SMODS.localize_box(lines, args)
    local strings = {}
    for i, part in ipairs(lines) do strings[i] = part_text(part, args) end
    local pieces = bidi.visual_parts(strings)
    if not pieces then return localize_box_ref(lines, args) end

    local visual_lines = {}
    for i, piece in ipairs(pieces) do
        visual_lines[i] = {control = lines[piece.part].control, strings = {piece.text}}
    end
    line_is_visual = true
    local ok, nodes = pcall(localize_box_ref, visual_lines, args)
    line_is_visual = false
    if not ok then error(nodes, 0) end

    for _, node in ipairs(nodes) do
        node.config.he_visual = true
        if node.nodes and node.nodes[1] then node.nodes[1].config.he_visual = true end
    end
    return nodes
end

-- Returns the text of an element that sits inline in a row, or nil. `wrapped` is
-- true for a plain column around a single text (the game's "label : value" tables).
local function inline_text(el)
    local c = getmetatable(el) == UIElement and el.config
    if not c or c.he_visual or c.vert then return end
    if el.UIT == G.UIT.T then
        return tostring(c.ref_table and c.ref_table[c.ref_value] or c.text or ''), el
    elseif el.UIT == G.UIT.O and c.object and getmetatable(c.object) == DynaText then
        -- A DynaText can cycle through several strings (Misprint): one in Hebrew decides.
        local first
        for _, s in ipairs(c.object.config.string) do
            if type(s) == 'table' then
                s = (s.prefix or '') .. tostring(s.ref_table and s.ref_table[s.ref_value] or s.string or '') .. (s.suffix or '')
            end
            if bidi.has_hebrew(s) then return s, el end
            first = first or tostring(s)
        end
        return first or '', el
    elseif el.UIT == G.UIT.C and #el.children == 1 and not c.button and (not c.colour or c.colour[4] < 0.01)
        and el.children[1].UIT == G.UIT.T then
        local text, inner = inline_text(el.children[1])
        return text, inner, true
    end
end

local function flip_align(c)
    if c.align and not c.he_flipped then
        c.align = c.align:gsub('[lr]', {l = 'r', r = 'l'})
        c.he_flipped = true
    end
end

-- Order in which a container lays out its children. Only the layout changes:
-- game code looks children up by index, so node.children must stay as it is.
function HebrewBalatro.layout_order(node)
    local children, order, first = node.children, nil, 1
    -- Left-aligned lines of text: speech bubbles, challenge rules.
    if children[1] and children[1].config.he_visual then flip_align(node.config) end
    while first <= #children do
        local strings, inner, has_wrapped, has_colon, last = {}, {}, false, false, first - 1
        for i = first, #children do
            local text, el, wrapped = inline_text(children[i])
            if not text then break end
            strings[#strings + 1] = text == '' and '0' or text
            inner[#inner + 1] = el
            has_wrapped = has_wrapped or wrapped
            has_colon = has_colon or text:match('^%s*:%s*$') ~= nil
            last = i
        end
        -- Wrapped texts can also be unrelated columns, so those need the ":" cell.
        local pieces = #strings > 1 and (not has_wrapped or has_colon) and bidi.visual_parts(strings)
        if pieces then
            order = order or {unpack(children)}
            local count, pos = {}, first
            for _, p in ipairs(pieces) do
                if not count[p.part] then
                    order[pos], pos = children[first + p.part - 1], pos + 1
                end
                count[p.part] = (count[p.part] or 0) + 1
            end
            for _, p in ipairs(pieces) do
                local c = inner[p.part].config
                if count[p.part] == 1 and inner[p.part].UIT == G.UIT.T and not c.ref_table and c.text ~= '' then
                    c.he_line, c.he_line_source = p.text, c.text
                end
            end
            if has_wrapped then
                for i = first, last do flip_align(children[i].config) end
            end
        end
        first = math.max(last, first) + 1
    end
    return order or children
end
