-- Run from the mod folder with any Lua 5.1 / LuaJIT:  luajit tests/bidi_test.lua
-- Expected values are the characters as drawn on screen, from left to right.
-- (An editor with BiDi support shows this file's Hebrew reordered.)
local bidi = dofile(arg and arg[1] or 'bidi.lua')

local function reverse(s)
    local t = {}
    for c in s:gmatch('[%z\1-\127\194-\244][\128-\191]*') do table.insert(t, 1, c) end
    return table.concat(t)
end

-- expected is a list of pieces from left to right. Hebrew pieces are written
-- normally, marked with h(), so the test stays readable.
local h = reverse
local function check(input, ...)
    local expected, got = table.concat({...}), bidi.visual(input)
    assert(got == expected, ('\n input    %s\n expected %s\n got      %s'):format(input, expected, got))
end

check('Joker (x2)', 'Joker (x2)')                                  -- no Hebrew: untouched
check('שלום', h'שלום')
check("ג'וקר כחול", h"ג'וקר כחול")                                 -- geresh inside a word
check('(חייב להיות מקום)', '(', h'חייב להיות מקום', ')')           -- brackets still enclose
check('(כרגע 0)', '(0 ', h'כרגע', ')')                             -- bracket next to a number
check("(כרגע +104 צ'יפים)", '(', h"צ'יפים", ' +104 ', h'כרגע', ')') -- sign left of its number
check('קבל ₪3', '₪3 ', h'קבל')
check('קבל -₪3', '-₪3 ', h'קבל')
check('1 ל-4', '4-', h'ל', ' 1')                                   -- prefix hyphen, not a minus
check('ו+4 מכפיל', h'מכפיל', ' +4', h'ו')                             -- a plus is always a sign
check('עמוד 2/15', '2/15 ', h'עמוד')
check('סיכוי 1.5%, בערך', h'בערך', ' ,1.5% ', h'סיכוי')
check('X2 מכפיל!', '!', h'מכפיל', ' X2')
check('בקר ב-playbalatro.com', 'playbalatro.com-', h'ב', ' ', h'בקר')
check('אחת.\nTwo.\nשלוש', '.', h'אחת', '\nTwo.\n', h'שלוש')          -- lines keep their order
check('שיר Hex (Remix) חדש', h'חדש', ' Hex (Remix) ', h'שיר')

-- Segments are ordered together: "(" and ")" stay on the outside, and the number
-- segment lands between the words around it.
local got = {}
for i, p in ipairs(bidi.visual_parts({'(כרגע ', 'X2', ' מכפיל)'})) do got[i] = p.part .. p.text end
assert(table.concat(got, '|') == '3(' .. h'מכפיל' .. ' |2X2|1 ' .. h'כרגע' .. ')', table.concat(got, '|'))
assert(bidi.visual_parts({'+4', ' Mult'}) == nil)

print('bidi_test: ok')
