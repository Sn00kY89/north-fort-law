-- CODENAME: NORTH FORT LAW: the "Paradise Taxi" phone app, drawn on the phone the player holds. Outside it is the dull
-- app of a taxi firm (the cover); Jason presses Y and gets the black side: order, chat, rank, pay, hideouts.
-- Lucia, or anyone who cannot be read, only ever sees the cover. Design
-- main.luau loads this module with require() and, every tick, calls M.input and M.screenStep with a context
-- table (see the "ctx" fields used below).
--
-- How the page reaches the phone:
--   1. a render target of our own (GRAPHICS::_ALLOCATE_RENDER_TARGET);
--   2. put on the phone prop in the player's hand in place of its screen (GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY);
--   3. drawn into with HUD::SET_TEXT_RENDER_ID + GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV: plain boxes from a white game
--      texture, letters from the game's own font picture (vise.gameui.game_atlas);
--   4. the phone gets its own screen back when the app closes.
-- Keys on the cover: Y black side, B close. On the black side: Left / Right page, Up / Down pick or scroll (held down
-- too), X / Enter confirm (twice), Y backup at the hideout or turn down Hargrove's order, B back to the cover.
-- In the chat: A / Enter opens a conversation from the list, B goes back to the list; Left / Right change page from the list only.
-- Every page stays under LIMIT sprites: the game is said to keep about 400 a frame for all the scripts together.

-- When phone-kit is there (M.web, see assalto_web.luau) the page is a web page of its own and comes back as one picture; everything
-- else is the same, with one page more, the summary, and the pay inside the rank. Without it this file draws by itself.

-- Texts are UTF-8 and are read here byte by byte: the game's Luau has no utf8 library.

local M = {}

M.live = false
M.sel = 1
M.confirmUntil = nil :: number? -- X: waiting for the second press
M.refuseUntil = nil :: number? -- turning down Hargrove's order: waiting for the second press
M.page = "cover" -- or "ordine", "covi", "chat", "grado", "paga". Hargrove's messages are in WhatUp: "chat" is there only when VISE cannot put them
M.talk = nil :: string? -- on the chat page: whose conversation is open; nil = the list
M.web = nil :: any -- assalto_web.luau, or nil
M.sprites, M.dropped = 0, 0 -- drawn in the last tick, and left out because over the limit

---------------------------------------------------------------- look

local COL = {
    bg = { 8, 9, 12 }, bar = { 17, 19, 24 }, card = { 25, 27, 34 }, cardOn = { 38, 46, 62 }, his = { 38, 41, 51 }, mine = { 24, 84, 170 },
    keyBack = { 46, 50, 62 }, track = { 52, 56, 68 }, past = { 58, 86, 122 }, dim = { 122, 127, 142 },
    line = { 50, 54, 66 }, text = { 242, 243, 247 }, soft = { 172, 177, 190 },
    blue = { 104, 184, 255 }, gold = { 255, 200, 70 }, green = { 110, 240, 140 }, red = { 255, 90, 82 },
}
local TAXI = { cream = { 232, 229, 219 }, yellow = { 214, 170, 60 }, white = { 250, 249, 244 }, dark = { 38, 36, 32 }, mid = { 72, 69, 62 },
    line = { 200, 195, 182 }, glass = { 104, 122, 130 } }

-- logical page size (all layout below is in these units) and the render target size in pixels
local W, H = 480, 840
local PX_W, PX_H = 640, 1120

-- a plain white game texture, tinted for boxes
local WHITE_DICT, WHITE_TEX = "0xFEE7DFDA875924C4", -2113433239

---------------------------------------------------------------- state

local ctx: any = nil
local screen = { target = -1, phone = nil :: string?, previous = -1, failures = 0, lookups = 0 }
local font = { atlas = nil :: any, tex = 0, faces = nil :: any, tries = 0, nextTry = 0 }
local cur = { size = 20, face = "plain" }
local said: { [string]: boolean } = {}
local quads = 0 -- sprites drawn this tick
-- the chat: its rows for one state of the messages (key), rows scrolled up from the bottom, messages new at this visit
local chat = { key = "", rows = {} :: { any }, count = 0, up = 0, most = 0, fresh = 0, again = 0,
    days = {} :: { [number]: string? }, dayInk = 0 } -- the day of each message, and the sprites of the longest day line
local cut: { [string]: any } = {} -- [contact] = { from, s }: the last message on one line, worked out once
local LIMIT = 296
local cap: number = LIMIT
local waiting: any = nil -- what the second press of X is for
local readUntil, released = 0, false -- the warning about missing loot: until when X does not confirm it, and whether X was let go since
local backUntil = 0 -- B just used to leave the black side
local wasMission = true -- a mission already going on when the app opens does not count as starting

local function sayOnce(key: string, text: string)
    if not said[key] then
        said[key] = true
        ctx.log(text)
    end
end

local function toI32(n: number): number
    n = n % 4294967296
    return if n >= 2147483648 then n - 4294967296 else n
end

---------------------------------------------------------------- drawing primitives

local function quad(dict: string, tex: number, x: number, y: number, w: number, h: number, c: { number }, alpha: number?,
    u0: number?, v0: number?, u1: number?, v1: number?)
    if quads >= cap then
        M.dropped += 1
        return
    end
    quads += 1
    ctx.call("GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV", "u64,i32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->",
        dict, tex, (x + w * 0.5) / W, (y + h * 0.5) / H, w / W, h / H, 0,
        c[1], c[2], c[3], math.floor((alpha or 1) * 255), u0 or 0, v0 or 0, u1 or 1, v1 or 1)
end

local function box(x: number, y: number, w: number, h: number, c: { number }, alpha: number?)
    if w > 0 and h > 0 then
        quad(WHITE_DICT, WHITE_TEX, x, y, w, h, c, alpha)
    end
end

-- letters the game's font may not have: drawn as the plain letter with its accent on top. ACCENT: 1 grave, 2 acute
local PLAIN: { [number]: number } = { [0x2018] = 39, [0x2019] = 39 }
local ACCENT: { [number]: number } = {}
for letter, codes in { A = { 0xC0, 0xC1 }, E = { 0xC8, 0xC9 }, I = { 0xCC, 0xCD }, O = { 0xD2, 0xD3 }, U = { 0xD9, 0xDA },
    a = { 0xE0, 0xE1 }, e = { 0xE8, 0xE9 }, i = { 0xEC, 0xED }, o = { 0xF2, 0xF3 }, u = { 0xF9, 0xFA } } do
    for n, c in codes do
        PLAIN[c], ACCENT[c] = string.byte(letter), n
    end
end

-- Spanish, French, German, Portuguese. MARK: 3 diaeresis, 4 circumflex, 5 tilde, 6 cedilla: drawn with small boxes, in units of a pen stroke:
-- { x from the middle of the letter, y above its top (cedilla: below the line), width, height }
local MARKS = { [3] = { { -1.9, 1.9, 1.2, 1.2 }, { 0.7, 1.9, 1.2, 1.2 } }, [4] = { { -2, 1.5, 1.2, 1 }, { -0.9, 2.5, 1.8, 1 }, { 0.8, 1.5, 1.2, 1 } },
    [5] = { { -2.1, 2.3, 2.2, 0.9 }, { -0.1, 1.6, 2.2, 0.9 } }, [6] = { { -0.3, 0, 0.9, 1 }, { -0.9, -0.9, 1.7, 0.8 } } }
for letter, codes in { A = { 0xC4, 0xC2, 0xC3 }, E = { 0xCB, 0xCA }, I = { 0xCF, 0xCE }, O = { 0xD6, 0xD4, 0xD5 }, U = { 0xDC, 0xDB }, N = { [3] = 0xD1 }, C = { [4] = 0xC7 },
    a = { 0xE4, 0xE2, 0xE3 }, e = { 0xEB, 0xEA }, i = { 0xEF, 0xEE }, o = { 0xF6, 0xF4, 0xF5 }, u = { 0xFC, 0xFB }, n = { [3] = 0xF1 }, c = { [4] = 0xE7 } } do
    for n, c in codes :: any do
        PLAIN[c], ACCENT[c] = string.byte(letter), n + 2
    end
end
-- the opening signs are the closing ones upside down
local TURNED: { [number]: boolean } = { [0xBF] = true, [0xA1] = true }
PLAIN[0xBF], PLAIN[0xA1] = 63, 33

-- string.upper leaves the accented letters small: in UTF-8 the capital is 32 less (not for the division sign, nor for \195\159)
local function capitals(s: string): string
    return (string.gsub(string.upper(s), "\195([\160-\182\184-\190])", function(c: string): string
        return "\195" .. string.char(string.byte(c) - 32)
    end))
end

-- the shapes: boxes only. A round corner is made of plain boxes laid on each other, each a little shorter and a little narrower
-- (whole pixels, or the four corners come out different: a pixel is 0.75 here)
local function whole(n: number): number
    return math.floor(n / 0.75 + 0.5) * 0.75
end
local function round(x: number, y: number, w: number, h: number, c: { number }) -- 3 sprites
    x, y, w, h = whole(x), whole(y), whole(w), whole(h)
    box(x, y + 3.75, w, h - 7.5, c)
    box(x + 1.5, y + 1.5, w - 3, h - 3, c)
    box(x + 3.75, y, w - 7.5, h, c)
end
local function pill(x: number, y: number, w: number, h: number, c: { number }) -- the same for small things: 2 sprites
    x, y, w, h = whole(x), whole(y), whole(w), whole(h)
    box(x, y + 1.5, w, h - 3, c)
    box(x + 1.5, y, w - 3, h, c)
end
-- every card of both sides: whatever its shape becomes, it changes here. CARD = sprites it takes
local CARD = 6
local function card(x: number, y: number, w: number, h: number, c: { number }, edge: { number }?)
    round(x, y, w, h, edge or COL.line)
    round(x + 1.5, y + 1.5, w - 3, h - 3, c)
end

local function loadFont()
    if font.atlas or font.tries >= 30 or ctx.t < font.nextTry then
        return
    end
    font.tries += 1
    font.nextTry = ctx.t + 1
    local g = (vise :: any).gameui
    if type(g) ~= "table" or type(g.game_atlas) ~= "function" then
        font.tries = 30
        return
    end
    local ok, a = pcall(g.game_atlas)
    if not ok or type(a) ~= "table" or type(a.fonts) ~= "table" then
        return
    end
    -- glyphs come as a flat list, 7 numbers each: code, u, v, width, height, x offset, advance
    local faces = {}
    for _, f in a.fonts do
        local best = faces[f.face]
        if best == nil or f.size > best.size then
            local map = {}
            local list = f.glyphs
            for i = 1, #list, 7 do
                map[list[i]] = { u = list[i + 1], v = list[i + 2], w = list[i + 3], h = list[i + 4],
                    ox = list[i + 5], adv = list[i + 6] }
            end
            faces[f.face] = { size = f.size, map = map, top = f.cap_top, cap = f.cap }
        end
    end
    if faces.plain == nil then
        for _, f in faces do
            faces.plain = f
            break
        end
    end
    if faces.plain == nil then
        return
    end
    font.faces = faces
    font.tex = toI32(a.hash or vise.joaat(a.name))
    font.atlas = a
    sayOnce("font", "phone: game font ready")
    local missing = {}
    for c = 0xC0, 0xFF do -- in UTF-8 these are C3 and the code less 0x40
        if ACCENT[c] and faces.plain.map[c] == nil then
            table.insert(missing, "\195" .. string.char(c - 0x40))
        end
    end
    if #missing > 0 then
        local m = faces.plain.map
        sayOnce("accents", "phone: not in the game's font, accent drawn on the plain letter: " .. table.concat(missing, " ")
            .. (if m[96] then "" else " (no accent sign either: " .. (if m[39] then "apostrophe" else "none") .. ")"))
    end
end

local function setFont(size: number, face: string?)
    cur.size, cur.face = size, face or "plain"
end

local function face(): any
    local f = font.faces
    return f and (f[cur.face] or f.plain)
end

-- the character at byte i and where the next one starts; broken bytes become "?"
local function charAt(s: string, i: number): (number, number)
    local b = string.byte(s, i)
    if b < 0x80 then
        return b, i + 1
    end
    local more, code = 0, 0
    if b >= 0xF0 then
        more, code = 3, b - 0xF0
    elseif b >= 0xE0 then
        more, code = 2, b - 0xE0
    elseif b >= 0xC0 then
        more, code = 1, b - 0xC0
    else
        return 63, i + 1
    end
    for k = 1, more do
        local x = string.byte(s, i + k)
        if x == nil or x < 0x80 or x > 0xBF then
            return 63, i + k
        end
        code = code * 64 + x - 0x80
    end
    return code, i + more + 1
end

-- letters written with two: the font has neither, and there is no mark to draw
local TWO = { ["\195\159"] = "ss", ["\197\147"] = "oe", ["\197\146"] = "OE", ["\194\160"] = " ", ["\226\128\166"] = "..." }
local function plainText(s: string): string
    if not string.find(s, "[\194\197\195\226]") then
        return s
    end
    return (string.gsub(string.gsub(s, "[\194\195\197][\128-\191]", TWO), "\226\128\166", "..."))
end
local function glyph(f: any, code: number): any
    return f.map[code] or f.map[PLAIN[code] or -1]
end

-- the accent over a plain letter already drawn at x, y: the font's own sign, centred, so the text gets no wider.
-- Font cells are all as tall as the line and share the baseline: the sign is already at the height of a small letter's accent
local function accent(f: any, code: number, g: any, x: number, y: number, k: number, c: { number }, alpha: number?)
    local a = font.atlas
    local boxes = MARKS[ACCENT[code]]
    if boxes then
        local cap, top = f.cap or g.h * 0.51, f.top or g.h * 0.24
        local p = math.max(0.75, cap * k * 0.115)
        local low = ACCENT[code] == 6
        -- the top of the letter: a small one starts lower than a capital
        local base = y + (if low then top + cap elseif code >= 0xE0 then top + cap * 0.235 else top) * k
        local mid = x + (g.ox + g.w * 0.5) * k
        for _, b in boxes do
            box(mid + b[1] * p, if low then base - b[2] * p else base - (b[2] + b[4]) * p, b[3] * p, b[4] * p, c, alpha)
        end
        return
    end
    local m, turn = f.map[96], ACCENT[code] == 2
    if turn and f.map[0xB4] then
        m, turn = f.map[0xB4], false
    end
    m = m or f.map[39]
    if m == nil then
        return
    end
    local up = if code < 0xE0 then (f.cap or f.size * 0.7) * 0.3 else 0 -- over a capital
    local u0, u1 = m.u / a.width, (m.u + m.w) / a.width
    if turn then -- an acute is a grave seen in a mirror
        u0, u1 = u1, u0
    end
    quad(a.key, font.tex, x + (g.ox + (g.w - m.w) * 0.5) * k, y - up * k, m.w * k, m.h * k, c, alpha,
        u0, m.v / a.height, u1, (m.v + m.h) / a.height)
end

local function width(s: string): number
    s = plainText(s)
    local f = face()
    if f == nil then
        return #s * cur.size * 0.55
    end
    local k, w = cur.size / f.size, 0
    local i = 1
    while i <= #s do
        local code
        code, i = charAt(s, i)
        local g = glyph(f, code)
        if g then
            w += g.adv * k
        end
    end
    return w
end

local function write(x: number, y: number, s: string, c: { number }, alpha: number?)
    s = plainText(s)
    local f = face()
    if f == nil then
        return
    end
    local a = font.atlas
    local k = cur.size / f.size
    local i = 1
    while i <= #s do
        local code
        code, i = charAt(s, i)
        local g = glyph(f, code)
        if g then
            if code ~= 32 and g.w > 0 then
                local mark = ACCENT[code] ~= nil and f.map[code] == nil
                -- the accent takes the place of the dot of the i: only what is under the dot is drawn
                local cut = if mark and PLAIN[code] == 105 then (f.top or g.h * 0.24) + (f.cap or g.h * 0.51) * 0.235 else 0
                if TURNED[code] and f.map[code] == nil then -- half a turn; its cell is not symmetrical: back on the line, a little below it
                    local down = ((f.top or g.h * 0.24) * 2 + (f.cap or g.h * 0.51) * 1.25 - g.h) * k
                    quad(a.key, font.tex, x + g.ox * k, y - 4 + down, g.w * k, g.h * k, c, alpha,
                        (g.u + g.w) / a.width, (g.v + g.h) / a.height, g.u / a.width, g.v / a.height)
                else
                    quad(a.key, font.tex, x + g.ox * k, y - 4 + cut * k, g.w * k, (g.h - cut) * k, c, alpha,
                        g.u / a.width, (g.v + cut) / a.height, (g.u + g.w) / a.width, (g.v + g.h) / a.height)
                end
                if mark then
                    accent(f, code, g, x, y - 4, k, c, alpha)
                end
            end
            x += g.adv * k
        end
    end
end

-- how many sprites write() needs
local function letters(s: string): number
    s = plainText(s)
    local f, n, i = face(), 0, 1
    while f and i <= #s do
        local code
        code, i = charAt(s, i)
        local g = glyph(f, code)
        if g and code ~= 32 and g.w > 0 then
            local marks = MARKS[ACCENT[code] or 0]
            n += if ACCENT[code] == nil or f.map[code] ~= nil then 1 elseif marks then 1 + #marks else 2
        end
    end
    return n
end

local function writeRight(xr: number, y: number, s: string, c: { number })
    write(xr - width(s), y, s, c)
end

-- VISE stops the whole script when one tick takes too many steps (120000): nothing here measures the same letters twice
local function shorten(s: string, maxW: number): string
    if width(s) <= maxW then
        return s
    end
    local room, w, n, i = maxW - width("..."), 0, 0, 1
    while i <= #s do -- a whole letter at a time, never half of it
        local _, after = charAt(s, i)
        w += width(string.sub(s, i, after - 1))
        if w > room and n > 0 then
            break
        end
        n, i = after - 1, after
    end
    return string.sub(s, 1, n) .. "..."
end

-- the text in lines no wider than maxW, and the width of the widest
local function lines(s: string, maxW: number): ({ string }, number)
    local out, line, w, most = {}, "", 0, 0
    local space = width(" ")
    for word in string.gmatch(s, "%S+") do
        local ww = width(word)
        if line ~= "" and w + space + ww > maxW then
            table.insert(out, line)
            most = math.max(most, w)
            line, w = word, ww
        elseif line == "" then
            line, w = word, ww
        else
            line, w = line .. " " .. word, w + space + ww
        end
    end
    if line ~= "" then
        table.insert(out, line)
        most = math.max(most, w)
    end
    return out, most
end

---------------------------------------------------------------- the phone prop and our render target

local function findPhone(ped: string): string?
    local model = ctx.call("MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED", "h->u32", ped)
    for _, hand in { "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND", "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND" } do
        local e = ctx.call(hand, "h->h", ped)
        if e and vise.native.handle_valid(e) and ctx.call("ENTITY::GET_ENTITY_MODEL", "h->u32", e) == model and model ~= 0 then
            return e
        end
    end
    return nil
end

-- true when the phone our page is on has not been in the hand for a second. Looked at four times a second
local lost = { t = 0, since = nil :: number? }
function M.away(c: any, ped: string?): boolean
    ctx = c
    if screen.phone == nil or ped == nil then
        lost.since = nil
        return false
    end
    if ctx.t < lost.t and lost.t - ctx.t < 1 then
        return lost.since ~= nil and ctx.t - lost.since >= 1
    end
    lost.t = ctx.t + 0.25
    lost.since = if findPhone(ped) == screen.phone then nil else lost.since or ctx.t
    return lost.since ~= nil and ctx.t - lost.since >= 1
end

local function release()
    if screen.target < 0 then
        return
    end
    if screen.previous > 0 and screen.phone and vise.native.handle_valid(screen.phone) then
        ctx.call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", screen.phone, 0, screen.previous)
    end
    ctx.call("GRAPHICS::_DEALLOCATE_RENDER_TARGET", "i32->", screen.target)
    screen.target, screen.previous, screen.phone = -1, -1, nil
    lost.since = nil
end

function M.giveBack(c: any)
    ctx = c
    pcall(release)
end

-- true when our page is on the phone and ready to be drawn into
local function attach(ped: string): boolean
    if screen.phone == nil or not vise.native.handle_valid(screen.phone) then
        if screen.lookups >= 30 then
            return false
        end
        screen.lookups += 1
        local p = findPhone(ped)
        if p == nil then
            if screen.lookups == 30 then
                ctx.log("phone: the phone in your hand was not found")
            end
            return false
        end
        screen.phone, screen.previous = p, -1
    end
    if screen.target < 0 then
        local id = ctx.call("GRAPHICS::_ALLOCATE_RENDER_TARGET", "i32,i32,i32,b->i32", PX_W, PX_H, 28, false)
        if type(id) ~= "number" or id < 0 then
            screen.failures += 1
            ctx.log("phone: no render target (" .. tostring(id) .. ")")
            return false
        end
        screen.target = id
    end
    local on = ctx.call("HUD::_GET_ENTITY_RENDER_TARGET_ID", "h,i32->i32", screen.phone, 0)
    if type(on) == "number" and on ~= screen.target then
        if on > 0 then
            screen.previous = on
        end
        ctx.call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", screen.phone, 0, screen.target)
    end
    return true
end

---------------------------------------------------------------- keys

local function hit(key: string, pad: string): boolean
    return vise.input.just_pressed(key) or vise.input.pad_just_pressed(pad)
end

local function turn(page: string)
    M.page, M.sel = page, 1
    M.confirmUntil, M.refuseUntil, waiting, M.talk = nil, nil, nil, nil
    chat.up, chat.fresh = 0, 0
end

-- a conversation, on its newest message, or back to the list
local function talkTo(who: string?)
    M.talk = who
    chat.key, chat.up, chat.fresh = "", 0, 0
end

-- back to the taxis when the player is not Jason (or can't be read), and when a story mission starts
local function guard(): boolean
    local jason = ctx.jason() == true
    local mission = ctx.missione() == true
    if M.page ~= "cover" and (not jason or (mission and not wasMission)) then
        turn("cover")
        backUntil = ctx.t + 0.4
    end
    wasMission = mission
    return jason
end

local function webOn(): boolean
    return M.web ~= nil and M.web.usable()
end
local function blackPages(): { string }
    local l = ctx.pagine()
    if webOn() and (l[1] == "ordine" or l[1] == "covi") then
        table.insert(l, 1, "riepilogo")
        table.remove(l, table.find(l, "paga")) -- it is inside the rank
    end
    return l
end

-- the black pages of this moment; the page being read may have gone (the order became the list of hideouts)
local function pages(): { string }
    local l = blackPages()
    if M.page ~= "cover" and not table.find(l, M.page) then
        turn(l[1] or "cover")
    end
    return l
end

-- the game must not take B as well: on the black pages it only goes back to the cover
function M.holdsBack(c: any): boolean
    return M.page ~= "cover" or c.t < backUntil
end

-- the page cannot be drawn: the caller falls back to the game's own list
function M.broken(): boolean
    return screen.failures >= 3 or screen.lookups >= 30 or (font.atlas == nil and font.tries >= 30)
end

local function scroll()
    local step = 0
    if hit("UP", "DPAD_UP") then
        step, chat.again = 3, ctx.t + 0.35
    elseif hit("DOWN", "DPAD_DOWN") then
        step, chat.again = -3, ctx.t + 0.35
    elseif ctx.t >= chat.again then
        chat.again = ctx.t + 0.05
        if vise.input.is_down("UP") or vise.input.pad_is_down("DPAD_UP") then
            step = 1
        elseif vise.input.is_down("DOWN") or vise.input.pad_is_down("DPAD_DOWN") then
            step = -1
        end
    end
    if webOn() then
        if step ~= 0 then
            M.web.scroll(step)
        end
        return
    end
    chat.up = math.clamp(chat.up + step, 0, chat.most)
end

-- true at the second press within 4 seconds (or as given), for the same thing
local function twice(what: any, seconds: number?): boolean
    if M.confirmUntil and waiting == what then
        M.confirmUntil, waiting = nil, nil
        return true
    end
    M.confirmUntil, waiting = ctx.t + (seconds or 4), what
    return false
end

-- the order, the hideout list and the raid under way
local function raidKeys()
    local o = ctx.op()
    if o then
        M.refuseUntil = nil
        if hit("Y", "Y") and ctx.rinforzi() then
            M.confirmUntil = nil
            ctx.chiama()
        elseif hit("RETURN", "X") then
            local cash, doubt = ctx.solo_contanti()
            if cash then -- another key than calling it off: the first press of one never confirms the other
                local again = M.confirmUntil ~= nil and waiting == "contanti_forse"
                if doubt and again and (ctx.t < readUntil or not released) then -- too soon to have read it
                    released = false
                elseif twice(if doubt then "contanti_forse" else "contanti", if doubt then 12 else nil) then
                    ctx.contanti(doubt)
                elseif doubt then
                    readUntil, released = ctx.t + 1.5, false
                end
            elseif twice(o) then
                ctx.annulla()
            end
        end
        return
    end
    local list = ctx.covi()
    if #list == 0 then
        M.confirmUntil, M.refuseUntil = nil, nil
        return
    end
    local step = (hit("DOWN", "DPAD_DOWN") and 1) or (hit("UP", "DPAD_UP") and -1) or 0
    M.sel = (math.clamp(M.sel, 1, #list) - 1 + step) % #list + 1
    local e = list[M.sel]
    if step ~= 0 then
        M.confirmUntil, M.refuseUntil = nil, nil
    elseif e.ordine and hit("Y", "Y") then
        M.confirmUntil = nil
        if M.refuseUntil then
            M.refuseUntil = nil
            ctx.rifiuta()
        else
            M.refuseUntil = ctx.t + 4
        end
    elseif hit("RETURN", "X") then
        M.refuseUntil = nil
        if twice(e.covo) then
            ctx.scegli(e.covo)
        end
    end
end

-- returns true when the player closes the app
function M.input(c: any): boolean
    ctx = c
    local jason = guard()
    if M.confirmUntil and ctx.t > M.confirmUntil then
        M.confirmUntil = nil
    end
    if M.refuseUntil and ctx.t > M.refuseUntil then
        M.refuseUntil = nil
    end
    if not (hit("RETURN", "X") or vise.input.is_down("RETURN") or vise.input.pad_is_down("X")) then
        released = true
    end
    local back = hit("BACKSPACE", "B")
    if M.page == "cover" then
        if back then
            return true
        elseif jason and M.live and hit("Y", "Y") then
            turn(blackPages()[1] or "cover")
        end
        return false
    elseif back and M.talk then
        talkTo(nil)
        return false
    elseif back then
        turn("cover")
        backUntil = ctx.t + 0.4
        return false
    elseif not M.live then -- nothing on screen yet: no key does anything
        return false
    end
    local l = pages()
    if M.talk then
        scroll()
        return false
    end
    local side = (hit("RIGHT", "DPAD_RIGHT") and 1) or (hit("LEFT", "DPAD_LEFT") and -1) or 0
    if side ~= 0 and #l > 1 then
        turn(l[(table.find(l, M.page) :: number - 1 + side) % #l + 1])
    elseif M.page == "riepilogo" then
        if hit("RETURN", "A") then
            turn(l[2])
        end
    elseif M.page == "chat" and webOn() then -- the conversation is the page
        scroll()
    elseif M.page == "chat" then
        local who = ctx.contatti()
        local step = (hit("DOWN", "DPAD_DOWN") and 1) or (hit("UP", "DPAD_UP") and -1) or 0
        M.sel = (math.clamp(M.sel, 1, #who) - 1 + step) % #who + 1
        if step == 0 and hit("RETURN", "A") then
            talkTo(who[M.sel].id)
        end
    elseif M.page == "ordine" or M.page == "covi" then
        raidKeys()
    end
    return false
end

---------------------------------------------------------------- the cover: a dull taxi firm

local function km(m: number): string
    return if m < 1000 then string.format("%.0f m", m) else string.format("%.1f km", m / 1000)
end

-- a pad key as a letter in a box; returns where the text after it starts
local function key(x: number, y: number, letter: string, back: { number }, ink: { number }): number
    pill(x, y, 28, 28, back)
    setFont(18, "bold")
    write(x + 14 - width(letter) * 0.5, y + 7, letter, ink)
    return x + 38
end

-- a small title in capitals, smaller still when it has to fit
local function label(x: number, y: number, s: string, maxW: number, c: { number })
    s = capitals(s)
    local size = 14
    setFont(size, "bold")
    while size > 9 and width(s) > maxW do
        size -= 0.5
        setFont(size, "bold")
    end
    write(x, y, s, c)
end

-- our round taxi, 60 x 60, in boxes
local function taxiSign(x: number, y: number)
    for _, r in { { 0, 20, 60, 20 }, { 2, 13, 56, 34 }, { 5, 8, 50, 44 }, { 10, 4, 40, 52 }, { 18, 1, 24, 58 } } do
        box(x + r[1], y + r[2], r[3], r[4], TAXI.dark)
    end
    box(x + 24, y + 9, 12, 5, TAXI.yellow) -- roof light
    box(x + 19, y + 15, 22, 13, TAXI.white) -- cabin, windscreen
    box(x + 21, y + 17, 18, 11, TAXI.glass)
    box(x + 13, y + 41, 7, 6, TAXI.white) -- tyres
    box(x + 40, y + 41, 7, 6, TAXI.white)
    box(x + 10, y + 27, 40, 14, TAXI.white) -- body
    box(x + 13, y + 31, 6, 6, TAXI.yellow) -- lights
    box(x + 41, y + 31, 6, 6, TAXI.yellow)
    box(x + 23, y + 33, 14, 3, TAXI.dark) -- grille
end

local function cover(jason: boolean)
    local v = ctx.copertina()
    box(0, 0, W, H, TAXI.cream)
    box(0, 0, W, 104, TAXI.yellow)
    taxiSign(20, 22)
    setFont(28, "bold")
    write(94, 26, "PARADISE TAXI", TAXI.dark)
    setFont(18)
    write(94, 62, ctx.testo("cop_sotto"), TAXI.dark)
    local function part(y: number, h: number, title: string): number
        card(16, y, W - 32, h, TAXI.white, TAXI.line)
        label(34, y + 16, ctx.testo(title), W - 68, TAXI.mid)
        return y + 46
    end
    local function row(y: number, left: string, right: string, first: boolean?)
        if not first then
            box(34, y - 9, W - 68, 1, TAXI.line)
        end
        setFont(19)
        write(34, y, left, TAXI.dark)
        writeRight(W - 34, y, right, TAXI.mid)
    end
    if v.quote then -- not a partner yet: no figures
        card(16, 124, W - 32, 76, TAXI.white, TAXI.line)
        setFont(20)
        write(34, 153, ctx.testo("cop_quote"), TAXI.dark)
    else
        local y = part(122, 136, "cop_bonifico")
        setFont(38, "bold")
        write(34, y - 2, v.bonifico or ctx.testo("cop_bonifico_no"), TAXI.dark)
        setFont(17)
        write(34, y + 52, ctx.testo("cop_parte"), TAXI.mid)
        y = part(272, 126, "cop_oggi")
        row(y, ctx.testo("cop_corse"), tostring(v.corse), true)
        row(y + 38, ctx.testo("cop_servizio"), tostring(v.servizio))
        y = part(412, 202, "cop_flotta")
        for i, n in { 12, 31, 45 } do
            row(y, string.format(ctx.testo("cop_taxi"), n), ctx.testo(if i == v.pausa then "cop_pausa" else "cop_servizio"), i == 1)
            y += 38
        end
        row(y, ctx.testo("cop_auto"), ctx.testo("cop_officina"))
    end
    box(16, H - 66, W - 32, 1, TAXI.mid, 0.5)
    if jason and #ctx.pagine() > 0 then -- Lucia never sees that there is more
        local new = ctx.nuovi()
        local x = key(20, H - 50, "Y", TAXI.dark, TAXI.white)
        setFont(18)
        write(x, H - 43, if new > 0 then string.format(ctx.testo("cop_soci_nuovi"), new) else ctx.testo("cop_soci"), TAXI.dark)
    end
    local close = ctx.testo("cop_chiudi")
    setFont(18)
    local x = W - 20 - width(close)
    write(x, H - 43, close, TAXI.dark)
    key(x - 38, H - 50, "B", TAXI.dark, TAXI.white)
end

---------------------------------------------------------------- the black side

local TITLE = { riepilogo = "web_riepilogo", ordine = "pag_ordine", covi = "pag_covi", chat = "pag_chat", grado = "pag_grado", paga = "pag_paga" }
local BAR = H - 66 -- the pages at the bottom; the keys are just above, and the page ends at LOW
local HINT = BAR - 38
local LOW = HINT - 10
local TOP = 66 -- where a page starts, under the title

-- a chevron: the V of the game's font without the space around it, squeezed. One sprite
local function chevron(x: number, y: number, w: number, h: number, c: { number })
    local fs, a = font.faces, font.atlas
    local f = fs.heavy or fs.bold or fs.plain
    local g = f.map[86]
    if g then
        local v = g.v + (f.top or g.h * 0.24)
        quad(a.key, font.tex, x, y, w, h, c, 1, g.u / a.width, v / a.height, (g.u + g.w) / a.width, (v + (f.cap or g.h * 0.51)) / a.height)
    end
end

-- the picture of each page in the bar, 26 x 26: ink, and the colour behind it
local ICON: { [string]: (number, number, { number }, { number }) -> () } = {
    ordine = function(x, y, c, back) -- a sheet on a clipboard
        box(x + 4, y + 3, 18, 22, c)
        box(x + 9, y, 8, 6, c)
        box(x + 8, y + 10, 10, 3, back)
        box(x + 8, y + 16, 10, 3, back)
    end,
    covi = function(x, y, c, back) -- a house
        box(x + 10, y + 1, 6, 4, c)
        box(x + 6, y + 5, 14, 4, c)
        box(x + 2, y + 9, 22, 4, c)
        box(x + 5, y + 13, 16, 12, c)
        box(x + 10, y + 17, 6, 8, back)
    end,
    chat = function(x, y, c, back) -- a bubble
        pill(x + 1, y + 3, 24, 16, c)
        box(x + 6, y + 19, 5, 5, c)
        box(x + 6, y + 10, 14, 3, back)
    end,
    grado = function(x, y, c, _)
        chevron(x + 2, y + 2, 22, 13, c)
        chevron(x + 2, y + 11, 22, 13, c)
    end,
    paga = function(x, y, c, back) -- a banknote
        box(x, y + 5, 26, 17, c)
        box(x + 2, y + 7, 22, 13, back)
        pill(x + 8, y + 8.5, 10, 10, c)
    end,
}

-- one chevron more for each rank, then a star
local function badge(x: number, y: number, rank: number, c: { number })
    if rank >= 5 then
        box(x + 13, y, 4, 7, c)
        box(x + 11, y + 6, 8, 5, c)
        box(x + 1, y + 10, 28, 5, c)
        box(x + 6, y + 14, 18, 6, c)
        box(x + 4, y + 19, 8, 6, c)
        box(x + 18, y + 19, 8, 6, c)
        return
    end
    local step = 7
    local at = y + 6 - (rank - 1) * step * 0.5
    for _ = 1, rank do
        chevron(x + 3, at, 24, 13, c)
        at += step
    end
end

-- above the bar, or at the bottom when there is none: what B does
local function backTo(where: string, y: number)
    setFont(17)
    local x = W - 22 - width(where)
    write(x, y + 7, where, COL.soft)
    key(x - 38, y, "B", COL.keyBack, COL.text)
end

local function frame(l: { string })
    box(0, 0, W, H, COL.bg)
    setFont(21, "bold")
    write(22, 24, "NORTH FORT LAW", COL.text)
    if M.talk then -- the whole page to the conversation: the contact's name, and no pages (they change only from the list)
        for _, c in ctx.contatti() do
            if c.id == M.talk then
                setFont(18, "bold")
                write(22, 58, c.nome, COL.blue)
            end
        end
        setFont(15)
        write(22, H - 36, ctx.testo("ind_scorri"), COL.soft)
        backTo(ctx.testo("pag_chat"), H - 44)
        return
    end
    box(0, BAR, W, H - BAR, COL.bar)
    box(0, BAR, W, 1, COL.line)
    local new = ctx.nuovi()
    local each = W / #l
    for i, name in l do
        local on = name == M.page
        local mid = each * (i - 0.5)
        local c = if on then COL.blue else COL.soft
        ICON[name](mid - 13, BAR + 9, c, COL.bar)
        if on then
            box(mid - 24, BAR, 48, 3, COL.blue)
        end
        setFont(16, "bold")
        local s = ctx.testo(TITLE[name])
        write(mid - width(s) * 0.5, BAR + 41, s, c)
        if name == "chat" and new > 0 then
            local n = tostring(new)
            setFont(13, "bold")
            local w = math.max(18, width(n) + 10)
            pill(mid + 9, BAR + 5, w, 18, COL.red)
            write(mid + 9 + (w - width(n)) * 0.5, BAR + 9, n, COL.text)
        end
    end
    if M.page == "chat" then
        local x = key(22, HINT, "A", COL.keyBack, COL.text)
        setFont(17)
        write(x, HINT + 7, ctx.testo("ind_apri"), COL.soft)
    elseif M.page == "covi" and not ctx.op() then
        setFont(15)
        write(22, HINT + 8, ctx.testo("ind_scorri"), COL.soft)
    end
    backTo(ctx.testo("ind_taxi"), HINT)
end

-- a line with its key: the label, or "press again" in red while the second press is awaited
local function action(y: number, letter: string, name: string, pending: boolean, on: boolean, c: { number }?)
    local x = key(32, y, letter, if on then COL.text else COL.line, COL.bg)
    setFont(20, "bold")
    write(x, y + 6, if pending then ctx.testo("ancora") else name, if pending then COL.red elseif on then c or COL.text else COL.soft)
end

local function paragraph(y: number, s: string, size: number, c: { number }): number
    setFont(size)
    for _, l in (lines(s, W - 64)) do
        write(32, y, l, c)
        y += size + 9
    end
    return y
end
-- how tall paragraph() will be
local function tall(s: string, size: number): number
    setFont(size)
    return #lines(s, W - 64) * (size + 9)
end

-- a small card, half the page: a title and a big figure
local HALF = (W - 28 - 12) / 2
local function small(right: boolean, y: number, title: string, amount: string, c: { number }?)
    local x = if right then 14 + HALF + 12 else 14
    card(x, y, HALF, 92, COL.card)
    label(x + 18, y + 17, title, HALF - 36, COL.soft)
    setFont(30, "bold")
    if width(amount) > HALF - 32 then
        setFont(24, "bold")
    end
    write(x + 18, y + 43, amount, c or COL.text)
end

-- "Gang - Area" as the hideouts are called: area, gang
local function split(name: string): (string, string?)
    local gang, area = string.match(name, "^(.-) %- (.+)$")
    return if area then area else name, gang
end

local function title(y: number, name: string): number
    setFont(28, "bold")
    if width(name) > W - 64 then
        setFont(23, "bold")
    end
    write(32, y, shorten(name, W - 64), COL.text)
    return y + 40
end

local function running(o: any)
    local area, gang = split(ctx.nome(o.covo))
    local cash, doubt = ctx.solo_contanti()
    local pending = M.confirmUntil ~= nil and waiting == (if not cash then o elseif doubt then "contanti_forse" else "contanti")
    local phase = if pending and cash and doubt then ctx.testo("contanti_forse") else ctx.fase()
    local y = TOP
    local h = 74 + tall(phase, 17) + (if gang then 28 else 0)
    card(14, y, W - 28, h, COL.card, COL.red)
    y = title(y + 20, area)
    if gang then
        setFont(18)
        write(32, y, gang, COL.soft)
        y += 28
    end
    paragraph(y, phase, 17, COL.text)
    y = TOP + h + 12
    if o.consegnato then
        local s = ctx.spiega(o)
        h = tall(s, 17) + 26
        card(14, y, W - 28, h, COL.card)
        paragraph(y + 17, s, 17, COL.soft)
        y += h + 12
    end
    local r = ctx.rinforzi()
    if r then
        h = 72 + tall(r.riga, 17) + tall(r.sotto, 17)
        card(14, y, W - 28, h, COL.card)
        action(y + 16, "Y", ctx.testo("ord_rinforzi"), false, r.pronto)
        local at = paragraph(y + 60, r.riga, 17, if r.stato then COL.green else COL.soft)
        paragraph(at, r.sotto, 17, if r.pronto then COL.gold else COL.soft)
        y += h + 12
    end
    card(14, y, W - 28, 60, COL.card)
    action(y + 16, "X", ctx.testo(if o.consegnato then "concludi_op" elseif cash then "ord_contanti" else "ord_annulla"),
        pending, true, if o.consegnato or cash then nil else COL.red)
end

-- the gear and the keys, the same under the order and under the list
local START = 142 -- its height with the order's second key; without it, 44 less
local function start(y: number, e: any)
    local gear = ctx.in_tenuta()
    card(14, y, W - 28, if e.ordine then START else START - 44, COL.card)
    setFont(17)
    write(32, y + 16, ctx.testo(if gear then "ord_tuta" else "ord_tuta_no"), if gear then COL.soft else COL.gold)
    action(y + 52, "X", ctx.testo("ord_via"), M.confirmUntil ~= nil, gear)
    if e.ordine then
        action(y + 96, "Y", ctx.testo("ord_rifiuta"), M.refuseUntil ~= nil, true)
    end
end

local function nothing(): number -- no order: says so in a card
    local s = ctx.testo("ord_nessuno")
    local h = tall(s, 20) + 34
    card(14, TOP, W - 28, h, COL.card)
    paragraph(TOP + 21, s, 20, COL.text)
    return TOP + h + 12
end

local function orderPage()
    local e = ctx.covi()[1]
    if e == nil then
        local y = nothing()
        if ctx.senza_ordine() then -- gear on, and nothing to do yet
            local s = ctx.testo("senza_ordine")
            card(14, y, W - 28, tall(s, 17) + 30, COL.card)
            paragraph(y + 19, s, 17, COL.gold)
        end
        return
    end
    local area, gang = split(e.nome)
    card(14, TOP, W - 28, 148, COL.card, COL.blue)
    label(32, TOP + 18, ctx.testo("ord_titolo"), W - 64, COL.soft)
    title(TOP + 44, area)
    setFont(18)
    if gang then
        write(32, TOP + 84, shorten(gang, W - 64), COL.soft)
    end
    setFont(16)
    write(32, TOP + 113, shorten(e.cosa or "", W - 64), COL.soft)
    small(false, TOP + 160, ctx.testo("ord_distanza"), km(e.d))
    small(true, TOP + 160, ctx.testo("ord_perc"), string.format("%d%%", ctx.grado().pct))
    start(TOP + 264, e)
end

-- the sprites of start(), whatever is being asked
local function startInk(e: any): number
    setFont(20, "bold")
    local again = letters(ctx.testo("ancora"))
    local n = CARD + 3 + math.max(again, letters(ctx.testo("ord_via"))) + (if e.ordine then 3 + math.max(again, letters(ctx.testo("ord_rifiuta"))) else 0)
    setFont(17)
    return n + letters(ctx.testo(if ctx.in_tenuta() then "ord_tuta" else "ord_tuta_no"))
end

local ROWS, ROW = 5, 66 -- or fewer and taller, when the names are too long for the sprites left: the card keeps its size
local function hideoutPage()
    local list = ctx.covi()
    if #list == 0 then
        nothing()
        return
    end
    M.sel = math.clamp(M.sel, 1, #list)
    local on = list[M.sel]
    label(28, TOP, ctx.testo("cov_scegli"), 200, COL.soft)
    local after = startInk(on)
    setFont(15)
    local detail = shorten(on.info, W - 64)
    local rest = quads + after + CARD + 2 + letters(detail)
    local first, last
    for rows = ROWS, 3, -1 do
        first = math.clamp(M.sel - rows // 2, 1, math.max(1, #list - rows + 1))
        last = math.min(#list, first + rows - 1)
        setFont(15)
        local need = rest + rows - 1 + letters(string.format(ctx.testo("cov_conta"), first, last, #list))
        for i = first, last do
            setFont(19, "bold")
            need += letters(shorten(list[i].nome, W - 158))
            setFont(17)
            need += letters(km(list[i].d))
        end
        if need <= LIMIT then
            break
        end
    end
    setFont(15)
    writeRight(W - 28, TOP, string.format(ctx.testo("cov_conta"), first, last, #list), COL.soft)
    -- one card for all of them, thin lines between; the rows take the room there is
    local y0 = TOP + 24
    local height = ROW * math.min(ROWS, #list)
    local each = height / (last - first + 1)
    card(14, y0, W - 28, height + 28, COL.card)
    local y = y0
    for i = first, last do
        local e = list[i]
        local h = if i == M.sel then each + 28 else each
        if i == M.sel then
            box(20, y + 6, W - 40, h - 12, COL.cardOn)
            box(20, y + 6, 4, h - 12, COL.blue)
        elseif i > first and i ~= M.sel + 1 then
            box(32, y, W - 64, 1, COL.line)
        end
        local at = y + each * 0.5 - 9
        setFont(19, "bold")
        write(32, at, shorten(e.nome, W - 158), if e.fatto then COL.soft elseif e.ordine then COL.blue else COL.text)
        setFont(17)
        writeRight(W - 30, at + 1, km(e.d), if i == M.sel then COL.text else COL.soft)
        if i == M.sel then
            setFont(15)
            write(32, at + 29, detail, COL.soft)
        end
        y += h
    end
    start(y0 + height + 40, on)
end

local function rankPage()
    local g = ctx.grado()
    local h = if g.incontro then 176 else 146
    card(14, TOP, W - 28, h, COL.card)
    label(32, TOP + 18, ctx.testo("pag_grado"), 200, COL.soft)
    setFont(32, "bold")
    write(32, TOP + 42, g.nome, COL.text)
    badge(W - 66, TOP + 40, g.g, COL.blue)
    local full = W - 64
    box(32, TOP + 90, full, 10, COL.track)
    box(32, TOP + 90, full * (if g.a then math.clamp((g.ops - g.da) / (g.a - g.da), 0, 1) else 1), 10, COL.blue)
    setFont(17)
    local s = if g.a then string.format(ctx.testo("gra_verso"), g.ops, g.a, g.poi) else ctx.testo("gra_max")
    if width(s) > full then
        setFont(15)
    end
    write(32, TOP + 111, s, COL.soft)
    if g.incontro then
        setFont(18, "bold")
        write(32, TOP + 141, ctx.testo("gra_incontro"), COL.blue)
    end
    local y = TOP + h + 12
    if #ctx.pagine() == 1 and ctx.senza_ordine() then -- gear on with no order yet, and no order page to say it
        y = paragraph(y, ctx.testo("senza_ordine"), 17, COL.gold) + 8
    end
    small(false, y, ctx.testo("ord_perc"), string.format("%d%%", g.pct))
    small(true, y, ctx.testo("pag_ultima"), g.ultima, COL.gold)
    y += 104
    local each = math.min(58, (LOW - y) / #g.gradi)
    card(14, y, W - 28, each * #g.gradi, COL.card)
    for i, r in g.gradi do
        local on = i == g.g
        if on then
            box(20, y + 6, W - 40, each - 12, COL.cardOn)
        elseif i > 1 and i ~= g.g + 1 then
            box(32, y, W - 64, 1, COL.line)
        end
        local c = if on then COL.text else COL.dim
        badge(28, y + each * 0.5 - 13, i, if on then COL.blue else COL.dim)
        setFont(19, "bold")
        write(76, y + each * 0.5 - 9, r.nome, c)
        writeRight(W - 32, y + each * 0.5 - 9, string.format("%d%%", r.pct), c)
        y += each
    end
end

local function payPage()
    local p = ctx.paga()
    local y = TOP
    local h = if p.aspetta then 142 else 114
    card(14, y, W - 28, h, COL.card)
    label(32, y + 18, ctx.testo(if p.aspetta then "pag_busta" else "pag_ultima"), W - 64, COL.soft)
    setFont(48, "bold")
    write(32, y + 44, if p.aspetta then p.busta else p.ultima, COL.gold)
    if p.aspetta then
        setFont(17)
        write(32, y + 108, ctx.testo("pag_dove"), COL.soft)
    end
    y += h + 12
    small(false, y, ctx.testo("pag_mezza"), p.mezzanotte)
    small(true, y, ctx.testo("pag_riuscite"), tostring(p.ops))
    y += 104
    local l = p.buste -- { n, s }, the newest last
    if #l < 2 then
        return
    end
    card(14, y, W - 28, 230, COL.card)
    label(32, y + 18, ctx.testo("pag_ultime"), W - 64, COL.soft)
    local most = 1
    for _, b in l do
        most = math.max(most, b.n)
    end
    local base, each = y + 210, (W - 64) / 6
    local x = 32 + (W - 64 - each * #l) * 0.5
    box(32, base, W - 64, 1, COL.line)
    for i, b in l do
        local h = math.max(3, 124 * b.n / most)
        local on = i == #l
        box(x + 13, base - h, each - 26, h, if on then COL.blue else COL.past)
        setFont(14, "bold")
        write(x + (each - width(b.s)) * 0.5, base - h - 21, b.s, if on then COL.text else COL.soft)
        x += each
    end
end

-- the list of who writes: name, the start of the last message, how many are unread. Being here reads nothing
local function listPage(y: number)
    local who = ctx.contatti()
    M.sel = math.clamp(M.sel, 1, #who)
    for i, c in who do
        card(14, y, W - 28, 88, COL.card, if i == M.sel then COL.blue else nil)
        pill(28, y + 20, 48, 48, COL.mine) -- the first letter of the name as a picture
        local first = string.match(c.nome, "(%S)%S*$") or ""
        setFont(26, "bold")
        write(52 - width(first) * 0.5, y + 31, first, COL.text)
        setFont(20, "bold")
        write(90, y + 19, c.nome, COL.text)
        local right = W - 30
        if c.nuovi > 0 then
            local n = tostring(c.nuovi)
            setFont(16, "bold")
            local w = math.max(26, width(n) + 14)
            right -= w
            pill(right, y + 15, w, 26, COL.blue)
            write(right + (w - width(n)) * 0.5, y + 21, n, COL.bg)
        end
        setFont(17)
        local k = cut[c.id]
        if not k or k.from ~= c.testo then
            k = { from = c.testo, s = shorten((string.gsub(c.testo, "%s+", " ")), W - 120) }
            cut[c.id] = k
        end
        write(90, y + 52, k.s, COL.soft)
        y += 98
    end
end

-- the messages, one card each, his on the left and Jason's on the right, the newest at the bottom. The rows are worked out again only
-- when the messages or the language change
local BIG, ROW = 27, 35 -- the letters of the messages and their lines: the sprites are few, large letters fill the page
local HOUR, HOUR_ROW = 17, 29
local CHAT_LIMIT = 345 -- a little over the other pages: the game itself stops at 400 for all the scripts
local BUBBLE = 3 -- sprites of a message's card: no border, there are many
local ASIDE = 56 -- the side a card leaves free, at least
local AT_ONCE = 3 -- messages laid out in one tick; the older ones follow in the next ticks, above
local laid: { [string]: any } = {} -- the messages already laid out
local inks: { [string]: number } = {} -- sprites of the small texts: days and hours
local function inkOf(s: string): number
    if inks[s] == nil then
        setFont(14)
        inks[s] = letters(s)
    end
    return inks[s]
end
local function chatRows()
    local state = ctx.chat_giro()
    if state == chat.key and chat.whole then
        return
    end
    if state ~= chat.key or chat.list == nil then
        chat.list = ctx.chat(M.talk)
    end
    local list = chat.list
    local todo, from = AT_ONCE, #list + 1
    while from > 1 do -- from the newest up
        local m = list[from - 1]
        local key = (if m.mio then "1" else "0") .. m.testo
        if laid[key] == nil then
            if todo == 0 then
                break
            end
            todo -= 1
            setFont(BIG)
            local text, w = lines(m.testo, W - 28 - ASIDE - 32)
            local q = {}
            for k, l in text do
                q[k] = letters(l)
            end
            laid[key] = { text = text, q = q, w = math.max(40, w) + 32 }
        end
        from -= 1
    end
    local rows = {}
    chat.days, chat.dayInk = {}, 0
    for i = from, #list do
        local m = list[i]
        if m.data then
            chat.days[i], chat.dayInk = m.data, math.max(chat.dayInk, inkOf(m.data) + 2)
        end
        local c = if m.mio then COL.mine else COL.his
        if m.giorno then
            table.insert(rows, { h = 44, n = i, s = m.giorno, q = inkOf(m.giorno) + 2 })
        elseif i > 1 then
            table.insert(rows, { h = 12, n = i, q = 0 })
        end
        local l = laid[(if m.mio then "1" else "0") .. m.testo]
        local w = l.w
        local x = if m.mio then W - 14 - w else 14 -- as wide as its longest line
        table.insert(rows, { h = 10, n = i, card = c, x = x, w = w, q = BUBBLE })
        for k, t in l.text do
            table.insert(rows, { h = ROW, n = i, s = t, card = c, x = x, w = w, q = l.q[k] })
        end
        if m.ora ~= "" then
            table.insert(rows, { h = HOUR_ROW, n = i, s = m.ora, small = true, card = c, x = x, w = w, q = inkOf(m.ora), mine = m.mio })
        else
            table.insert(rows, { h = 8, n = i, card = c, x = x, w = w, q = 0 })
        end
    end
    if chat.whole and chat.key ~= "" and chat.up > 0 then -- reading an older one: what is on screen stays there
        chat.up = math.max(0, chat.up + #rows - #chat.rows)
    end
    chat.key, chat.rows, chat.count, chat.whole = state, rows, #list, from == 1
end

local function dayLine(y: number, day: string)
    setFont(14)
    local w = width(day)
    local x = (W - w) * 0.5
    box(22, y + 4, x - 34, 1, COL.line)
    write(x, y, day, COL.soft)
    box(x + w + 12, y + 4, x - 34, 1, COL.line)
end

local function chatPage(alone: boolean)
    local y0 = if M.talk then 88 else TOP
    if alone and ctx.senza_ordine() then -- gear on with no order yet, and no order page to say it
        y0 = paragraph(y0, ctx.testo("senza_ordine"), 17, COL.gold) + 8
    end
    if not M.talk then
        listPage(y0)
        return
    end
    chatRows()
    local rows = chat.rows
    if #rows == 0 then
        paragraph(y0 + 20, ctx.testo("chat_vuota"), 20, COL.soft)
        ctx.letti()
        return
    end
    local top = y0
    if chat.dayInk > 0 then -- the day of the first message on screen stays above it
        y0 += 26
    end
    local room = H - 62 - y0
    -- only what fits both the screen and the sprites. From the oldest down: how far up it goes
    cap = CHAT_LIMIT
    local ink = CHAT_LIMIT - quads - 3 - BUBBLE - chat.dayInk -- the bar on the side, a card cut in two and the day on top
    local all, used, fit = 0, 0, 0
    for _, r in rows do
        all += r.h
        used += r.q
        if all <= room and used <= ink then
            fit += 1
        end
    end
    fit = math.max(1, fit)
    chat.most = #rows - fit
    chat.up = math.clamp(chat.up, 0, chat.most)
    chat.fresh = math.min(chat.fresh + ctx.nuovi(M.talk), chat.count)
    if chat.most > 0 then
        local tall = math.max(30, room * fit / #rows)
        box(W - 8, y0, 3, room, COL.track)
        box(W - 8, y0 + (room - tall) * (1 - chat.up / chat.most), 3, tall, COL.blue)
    end
    local low = #rows - chat.up
    local high, tall = low + 1, 0
    used = 0
    while high > 1 and tall + rows[high - 1].h <= room and used + rows[high - 1].q <= ink do
        high -= 1
        tall += rows[high].h
        used += rows[high].q
    end
    if high < low and rows[high].s and not rows[high].card then -- the same day is already on top
        tall -= rows[high].h
        high += 1
    end
    local day = chat.days[rows[high].n]
    if day then
        dayLine(top + 4, day)
    end
    local y = y0 -- under the day: with long messages the sprites end before the screen does
    local i = high
    while i <= low do
        local r = rows[i]
        if r.card then -- one card for all the rows of this message
            local h, k = 0, i
            while k <= low and rows[k].card and rows[k].n == r.n do
                h += rows[k].h
                k += 1
            end
            round(r.x, y, r.w, h, r.card)
            while i < k do
                local s = rows[i].s
                if s and rows[i].small then
                    setFont(HOUR)
                    writeRight(r.x + r.w - 14, y + 5, s, if r.n > chat.count - chat.fresh and not rows[i].mine then COL.blue else COL.soft)
                elseif s then
                    setFont(BIG)
                    write(r.x + 16, y + 5, s, COL.text)
                end
                y += rows[i].h
                i += 1
            end
        else
            if r.s then -- another day
                dayLine(y + 18, r.s)
            end
            y += r.h
            i += 1
        end
    end
    ctx.letti() -- on screen: read
    sayOnce("chat", string.format("phone: chat drawn, %d messages, %d sprites", chat.count, quads))
end

---------------------------------------------------------------- every tick

---------------------------------------------------------------- the same pages, for phone-kit

local told = { alone = false, t = -1, page = "", giro = "", list = {} :: { any }, texts = "" }
local TEXTS = { n_riepilogo = "web_riepilogo", n_ordine = "pag_ordine", n_covi = "pag_covi", n_chat = "pag_chat", n_grado = "pag_grado",
    t_aperto = "web_aperto", t_corso = "web_corso", t_fatto = "web_fatto", l_ordine = "web_l_ordine", l_corso = "web_l_corso", l_vicino = "web_l_vicino",
    apri = "web_apri", officina = "web_officina", contea = "web_contea", dentro = "web_dentro", fuori = "web_fuori", ignota = "web_ignota",
    refurtiva = "web_refurtiva", ultimo = "web_ultimo", distanza = "ord_distanza", perc = "ord_perc", nessuno = "ord_nessuno", squadra = "ord_rinforzi",
    busta = "pag_busta", ultima = "pag_ultima", mezza = "pag_mezza", riuscite = "pag_riuscite", incontro = "gra_incontro", vuota = "chat_vuota",
    chi = "chat_contatto", sotto = "cop_sotto", bonifico = "cop_bonifico", bonifico_no = "cop_bonifico_no", parte = "cop_parte", oggi = "cop_oggi",
    corse = "cop_corse", servizio = "cop_servizio", pausa = "cop_pausa", flotta = "cop_flotta", auto = "cop_auto", officina_cop = "cop_officina",
    quote = "cop_quote", chiudi = "cop_chiudi" }

local function orderForWeb(list: { any }, g: any): any
    local op = ctx.op()
    local o: any = { senza = if ctx.senza_ordine() then ctx.testo("senza_ordine") else nil }
    local c
    if op then
        c = op.covo
        local cash, doubt = ctx.solo_contanti()
        local pending = M.confirmUntil ~= nil and waiting == (if not cash then op elseif doubt then "contanti_forse" else "contanti")
        o.op, o.sicuro = true, pending or nil
        o.ripulito = op.consegnato or op.fase == "pulito" or op.fase == "rientro" or nil
        o.area, o.gang = split(ctx.nome(c))
        o.fase = if pending and cash and doubt then ctx.testo("contanti_forse") else ctx.fase()
        o.spiega = if op.consegnato then ctx.spiega(op) else nil
        o.x = ctx.testo(if pending then "ancora" elseif op.consegnato then "concludi_op" elseif cash then "ord_contanti" else "ord_annulla")
        local r = ctx.rinforzi()
        o.rin = if r then { pronto = r.pronto, riga = r.riga, sotto = r.sotto } else nil
    else
        local e = list[if M.page == "covi" then math.clamp(M.sel, 1, math.max(1, #list)) else 1]
        if not e then
            return o
        end
        c = e.covo
        o.area, o.gang = split(e.nome)
        o.km, o.tipo, o.vicino = km(e.d), if c.tipo then e.cosa else nil, not e.ordine or nil
        o.fatto, o.contea = if e.fatto then e.info else nil, c.contea
        local gear = ctx.in_tenuta()
        o.tuta, o.tuta_no = if gear then ctx.testo("ord_tuta") else nil, ctx.testo("ord_tuta_no")
        o.sicuro, o.sicuro_y = M.confirmUntil ~= nil or nil, M.refuseUntil ~= nil or nil
        o.x = ctx.testo(if o.sicuro then "ancora" else "ord_via")
        o.y = if e.ordine then ctx.testo(if o.sicuro_y then "ancora" else "ord_rifiuta") else nil
        o.nota = ctx.nota(c)
    end
    o.x0, o.y0, o.num = math.floor(c.x), math.floor(c.y), ctx.fascicolo(c)
    return o
end

-- gives the page what is on screen now. Four times a second is enough, or at once when the page changes or a key was pressed
local function tellWeb(jason: boolean)
    local web = M.web
    local asking = if M.confirmUntil or M.refuseUntil then "?" else ""
    local page = M.page .. asking .. M.sel
    if page == told.page and ctx.t < told.t and told.t - ctx.t < 1 then
        return
    end
    if M.page ~= "cover" then
        web.secret()
    end
    told.t, told.page = ctx.t + 0.25, page
    local texts = {}
    for k, v in TEXTS do
        texts[k] = ctx.testo(v)
    end
    web.give("testi", texts)
    local base: any = { p = M.page, nuovi = 0, freschi = 0 }
    if M.page == "cover" then
        local v = ctx.copertina()
        local new = ctx.nuovi()
        v.soci = if not jason or #ctx.pagine() == 0 then nil elseif new > 0 then string.format(ctx.testo("cop_soci_nuovi"), new) else ctx.testo("cop_soci")
        v.taxi = {}
        for i, taxi in { 12, 31, 45 } do
            v.taxi[i] = { n = string.format(ctx.testo("cop_taxi"), taxi), pausa = i == v.pausa }
        end
        web.give("copertina", v)
        web.give("base", base)
        return
    end
    base.pagine = blackPages()
    local h, m = ctx.call("CLOCK::GET_CLOCK_HOURS", "->i32"), ctx.call("CLOCK::GET_CLOCK_MINUTES", "->i32")
    local day = ctx.call("CLOCK::GET_CLOCK_DAY_OF_MONTH", "->i32")
    base.ora = if h and m then string.format("%02d:%02d", h, m) else ""
    base.giorno = if day then string.format(ctx.testo("chat_giorno"), day) else ""
    local who = ctx.contatti()[1]
    local giro = ctx.chat_giro()
    if giro ~= told.giro then
        told.giro, told.list = giro, if who then ctx.chat(who.id) else {}
    end
    if M.page == "chat" and who then
        base.con = who.nome
        chat.fresh = math.min(chat.fresh + ctx.nuovi(who.id), #told.list)
        base.freschi = chat.fresh
        web.give("chat", { lista = told.list })
        ctx.letti()
    end
    base.nuovi = ctx.nuovi()
    local g, p = ctx.grado(), ctx.paga()
    g.verso = if g.a then string.format(ctx.testo("gra_verso"), g.ops, g.a, g.poi) else ctx.testo("gra_max")
    g.quanto = if g.a then math.floor(100 * math.clamp((g.ops - g.da) / (g.a - g.da), 0, 1)) else 100
    web.give("grado", g)
    web.give("paga", { aspetta = p.aspetta, busta = p.busta, ultima = p.ultima, mezzanotte = p.mezzanotte })
    if M.page == "riepilogo" or M.page == "ordine" or M.page == "covi" then
        local list = ctx.covi()
        web.give("mappa", ctx.mappa())
        web.give("ordine", orderForWeb(list, g))
        if M.page == "covi" and not ctx.op() then
            local rows = {}
            for i, e in list do
                rows[i] = { nome = e.nome, km = km(e.d), info = e.info, fatto = e.fatto or nil, ordine = e.ordine }
            end
            local sel = math.clamp(M.sel, 1, math.max(1, #list))
            web.give("covi", { lista = rows, sel = sel, conta = (string.gsub(string.format(ctx.testo("cov_conta"), sel, sel, #list), "^%d+%-", "")) })
        end
        local last = nil
        for i = #told.list, 1, -1 do
            if not told.list[i].mio then
                last = told.list[i]
                break
            end
        end
        web.give("ultimo", if last and who then { chi = who.nome, testo = last.testo, ora = last.ora } else {})
    end
    web.give("base", base)
end

-- while the browser starts, only the first time: the taxi firm's sign
local function sign()
    box(0, 0, W, H, { 244, 241, 232 })
    box(0, 330, W, 150, { 242, 185, 47 })
    taxiSign(W * 0.5 - 28, 352)
    setFont(30, "bold")
    write((W - width("PARADISE TAXI")) * 0.5, 426, "PARADISE TAXI", TAXI.dark)
end

function M.screenStep(c: any, ped: string?, open: boolean)
    ctx = c
    loadFont()
    if not open or ped == nil or font.atlas == nil or screen.failures >= 3 then
        M.live = false
        release()
        if not open then
            if M.web then
                M.web.close()
            end
            told.page, told.alone = "", false
            turn("cover")
            screen.lookups = 0
            wasMission = true
        end
        return
    end
    if not attach(ped :: string) then
        M.live = false
        return
    end
    ctx.call("TXD::REQUEST_STREAMED_TXD", "u64->", WHITE_DICT)
    ctx.call("HUD::SET_TEXT_RENDER_ID", "i32->", screen.target)
    local ok, err = pcall(function()
        quads, M.dropped = 0, 0
        cap = LIMIT
        local jason = guard() -- the character may have changed since the last tick: before anything is drawn
        if jason then
            told.alone = false
        elseif webOn() and M.web.isSecret() then -- she sees the cover drawn here: no picture of the page is safe any more
            told.alone, told.page = true, ""
            M.web.close()
        end
        if webOn() and not told.alone then
            M.web.open()
            if M.page ~= "cover" then
                pages() -- the page being read may have gone
            end
            tellWeb(jason)
            local f = M.web.frame()
            if f then
                quad(f.key, toI32(f.tex), 0, 0, W, H, { 255, 255, 255 })
            else
                sign()
            end
            return
        end
        if M.page == "cover" then
            cover(jason)
            return
        end
        local l = pages()
        frame(l)
        if M.page == "chat" then
            chatPage(#l < 3)
        elseif M.page == "grado" then
            rankPage()
        elseif M.page == "paga" then
            payPage()
        elseif ctx.op() then
            running(ctx.op())
        elseif M.page == "covi" then
            hideoutPage()
        else
            orderPage()
        end
    end)
    ctx.call("HUD::SET_TEXT_RENDER_ID", "i32->", 1)
    M.sprites = quads
    if not ok then
        screen.failures += 1
        ctx.log("phone: drawing failed: " .. tostring(err))
        M.live = false
        release()
        return
    end
    if M.dropped > 0 then
        sayOnce("cut " .. M.page, "phone: page " .. M.page .. " cut, " .. M.dropped .. " sprites too many")
    end
    M.live = true
    sayOnce("drawn", "phone: Operazioni page drawn on the phone")
end

return M
