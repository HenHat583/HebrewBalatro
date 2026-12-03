-- Right-to-left text ordering for Hebrew.
--
-- Balatro runs on LOVE 11.5, which has no HarfBuzz and no BiDi: every string is
-- drawn strictly left to right, in memory order. So Hebrew has to be handed to
-- LOVE already in visual order. This file does that with the Unicode BiDi
-- algorithm (UAX #9) for a right-to-left line, without explicit embeddings.
--
-- No game dependencies, so it can be tested on its own: tests/bidi_test.lua

local M = {}

local MIRROR = {
    ['('] = ')', [')'] = '(', ['['] = ']', [']'] = '[',
    ['{'] = '}', ['}'] = '{', ['<'] = '>', ['>'] = '<',
}
local CLOSER = {['('] = ')', ['['] = ']', ['{'] = '}'}

local function split_chars(s, out, part, parts)
    for c in s:gmatch('[%z\1-\127\194-\244][\128-\191]*') do
        out[#out + 1] = c
        if parts then parts[#out] = part end
    end
end

local function codepoint(c)
    local a, b, d, e = c:byte(1, 4)
    if a < 0x80 then return a end
    if a < 0xE0 then return (a - 0xC0) * 0x40 + (b - 0x80) end
    if a < 0xF0 then return (a - 0xE0) * 0x1000 + (b - 0x80) * 0x40 + (d - 0x80) end
    return (a - 0xF0) * 0x40000 + (b - 0x80) * 0x1000 + (d - 0x80) * 0x40 + (e - 0x80)
end

-- Bidirectional class of a character.
local ASCII = {['+'] = 'ES', ['-'] = 'ES', [','] = 'CS', ['.'] = 'CS', [':'] = 'CS',
    ['/'] = 'CS', ['#'] = 'ET', ['$'] = 'ET', ['%'] = 'ET'}
local function class(c)
    local cp = codepoint(c)
    if cp < 0x80 then
        if c:match('%d') then return 'EN' end
        if c:match('%a') then return 'L' end
        return ASCII[c] or 'ON'
    end
    if (cp >= 0x0590 and cp <= 0x05FF) or (cp >= 0xFB1D and cp <= 0xFB4F) then return 'R' end
    if cp == 0xA0 then return 'CS' end
    if (cp >= 0xA2 and cp <= 0xA5) or cp == 0xB0 or cp == 0xB1 or (cp >= 0x20A0 and cp <= 0x20CF) then
        return 'ET' -- currency signs (including the shekel), degree, plus-minus
    end
    if cp < 0xC0 or cp == 0xD7 or cp == 0xF7 or (cp >= 0x2000 and cp <= 0x2BFF) then return 'ON' end
    return 'L'
end

function M.has_hebrew(s)
    -- U+0590..U+05FF are exactly the lead bytes 0xD6 (from 0x90) and 0xD7.
    return type(s) == 'string' and (s:find('\214[\144-\191]') or s:find('\215')) ~= nil
end

-- Resolve every character to a level: 1 = right-to-left, 2 = left-to-right.
local function levels(chars)
    local n, t = #chars, {}
    for i = 1, n do t[i] = class(chars[i]) end

    -- Not in UAX #9: keep a sign attached to the left of its number ("+4", "-1",
    -- "+₪3"), as the game writes them. A hyphen after a Hebrew letter ("ו-2") is
    -- a prefix hyphen, not a minus.
    for i = 1, n do
        if t[i] == 'ES' and (t[i - 1] ~= 'R' or chars[i] == '+') and t[i - 1] ~= 'EN'
            and (t[i + 1] == 'EN' or (t[i + 1] == 'ET' and t[i + 2] == 'EN')) then
            t[i] = 'EN'
        end
    end
    -- W4: a single separator between two numbers joins them.
    for i = 2, n - 1 do
        if (t[i] == 'ES' or t[i] == 'CS') and t[i - 1] == 'EN' and t[i + 1] == 'EN' then t[i] = 'EN' end
    end
    -- W5: currency and percent signs join an adjacent number.
    for i = 2, n do if t[i] == 'ET' and t[i - 1] == 'EN' then t[i] = 'EN' end end
    for i = n - 1, 1, -1 do if t[i] == 'ET' and t[i + 1] == 'EN' then t[i] = 'EN' end end
    -- W6: leftovers are neutral. W7: a number after Latin text is part of it.
    local strong = 'R'
    for i = 1, n do
        if t[i] == 'ES' or t[i] == 'ET' or t[i] == 'CS' then t[i] = 'ON' end
        if t[i] == 'R' or t[i] == 'L' then strong = t[i]
        elseif t[i] == 'EN' and strong == 'L' then t[i] = 'L' end
    end

    -- N0: both halves of a bracket pair get the same direction.
    local stack, pairs_ = {}, {}
    for i = 1, n do
        if t[i] == 'ON' then
            if CLOSER[chars[i]] then
                stack[#stack + 1] = i
            else
                for s = #stack, 1, -1 do
                    if CLOSER[chars[stack[s]]] == chars[i] then
                        pairs_[#pairs_ + 1] = {stack[s], i}
                        for k = #stack, s, -1 do stack[k] = nil end
                        break
                    end
                end
            end
        end
    end
    table.sort(pairs_, function(a, b) return a[1] < b[1] end)
    for _, p in ipairs(pairs_) do
        local found
        for i = p[1] + 1, p[2] - 1 do
            if t[i] == 'R' or t[i] == 'EN' then found = 'R'; break end
            if t[i] == 'L' then found = 'L' end
        end
        if found == 'L' then
            found = 'R'
            for i = p[1] - 1, 1, -1 do
                if t[i] == 'L' then found = 'L'; break end
                if t[i] == 'R' or t[i] == 'EN' then break end
            end
        end
        if found then t[p[1]], t[p[2]] = found, found end
    end

    -- N1/N2: other neutrals follow their surroundings; on a tie, the line (R).
    local i = 1
    while i <= n do
        if t[i] == 'ON' then
            local j = i
            while t[j + 1] == 'ON' do j = j + 1 end
            local dir = (t[i - 1] == 'L' and t[j + 1] == 'L') and 'L' or 'R'
            for k = i, j do t[k] = dir end
            i = j
        end
        i = i + 1
    end

    for k = 1, n do t[k] = t[k] == 'R' and 1 or 2 end
    return t
end

-- Returns the characters in visual order, and for each its logical index.
local function reorder(chars)
    local lv = levels(chars)
    local out, idx, i = {}, {}, #chars
    while i >= 1 do
        if lv[i] == 1 then
            out[#out + 1], idx[#idx + 1] = MIRROR[chars[i]] or chars[i], i
            i = i - 1
        else
            local j = i
            while lv[j - 1] == 2 do j = j - 1 end
            for k = j, i do out[#out + 1], idx[#idx + 1] = chars[k], k end
            i = j - 1
        end
    end
    return out, idx
end

-- Visual order of a text, line by line. Lines without Hebrew are returned unchanged.
function M.visual(s)
    if not M.has_hebrew(s) then return s end
    return (s:gsub('[^\n]+', function(line)
        if not M.has_hebrew(line) then return end
        local chars = {}
        split_chars(line, chars)
        return table.concat((reorder(chars)))
    end))
end

-- Visual order of a line made of several separately styled strings. The line is
-- ordered as a whole, because a bracket or a number in one segment depends on
-- its neighbours. Returns {{part = <index into strings>, text = <visual text>}}
-- from left to right, or nil if there is no Hebrew in the line.
function M.visual_parts(strings)
    if not M.has_hebrew(table.concat(strings)) then return nil end
    local chars, parts = {}, {}
    for p, s in ipairs(strings) do split_chars(s, chars, p, parts) end
    local out, idx = reorder(chars)
    local res = {}
    for k = 1, #out do
        local p, last = parts[idx[k]], res[#res]
        if last and last.part == p then last.text = last.text .. out[k]
        else res[#res + 1] = {part = p, text = out[k]} end
    end
    return res
end

return M
