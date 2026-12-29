--!strict
-- The phone app drawn as a web page by phone-kit (dazacode, MIT or Apache-2.0), when it is installed. This file only carries things:
-- the state of the app goes to the page, the page comes back as pictures. What the app does stays in assalto_tel.luau, which draws it
-- by itself when phone-kit is missing or does not answer.
-- phone-kit's plugin turns the event phone_kit.to_host into a line for its host, and each line of the host into phone_kit.host.
-- Its own runtime script is not needed: our tile, our keys and our screen on the phone stay ours. The page is in web/ (app.json, index.html).
local M = {}

local APP = "north-fort-law"
local PATIENCE = 8 -- seconds for the first picture: the browser starts with the first app of the session
local SILENCE = 5 -- seconds without the page drawing what it was given: it is stuck, and the keys would be pressed blindly
local KEEP = 2 -- pictures kept: the game draws a little behind us

local log: (string) -> () = function() end
local listed = false -- the host answered, and our page is there
local failed = false -- it did not draw in time, or it stopped: no more in this session
local asked = false
local now = 0
local opened: number? = nil -- since when our page is open
local ready = false -- the page is loaded and can take the state
local frames: { any } = {} -- { key, name, tex, seq }, the newest last
local leaving: { any } = {} -- { frame, at }: released a little later
local sent: { [string]: string } = {} -- what the page already has
local n, seen = 0, 0 -- number of the last state sent, and of the last one the page has drawn
local waiting: number? = nil -- since when the page owes a drawing
local drawn = false -- the page has drawn something since it was opened: before, it is empty
local black = false -- the page has been given something Lucia must not see. A picture does not say what is on it, and takes about 0.4 s
    -- to come (measured 2026-12-28): from then on none of them is for her
local hellos, nextHello = 0, 0

local function events(): any
    local e = (vise :: any).events
    return if type(e) == "table" and type(e.emit) == "function" and type(e.on) == "function" then e else nil
end
local function send(msg: any)
    local e = events()
    if e then
        pcall(e.emit, "phone_kit.to_host", msg)
    end
end
local function event(name: string, v: any)
    send({ t = "event", name = name, v = v })
end

-- VISE holds 16 pictures for all the mods, and may refuse to let one go while it is drawn: then again a little later
local function release(f: any): boolean
    local ok, done = pcall((vise :: any).gameui.picture_release, f.key)
    return ok and done == true
end
local function leave(f: any)
    table.insert(leaving, { f = f, at = now + 0.5, times = 0 })
end
local function drop()
    for _, f in frames do
        leave(f)
    end
    frames = {}
end

local function picture(path: any, seq: any)
    if not opened or not drawn or type(path) ~= "string" or type(seq) ~= "number" then
        return
    end
    local last = frames[#frames]
    if last and seq <= last.seq then
        return
    end
    local name = "nfl_page_" .. seq
    local ok, key = pcall((vise :: any).gameui.picture_load, path, name)
    if not ok or type(key) ~= "string" or (last and last.key == key) then
        return
    end
    table.insert(frames, { key = key, name = name, tex = vise.joaat(name), seq = seq })
    while #frames > KEEP do
        leave(table.remove(frames, 1))
    end
end

local function heard(msg: any)
    if type(msg) ~= "table" then
        return
    end
    if msg.t == "apps" and type(msg.list) == "table" then
        for _, a in msg.list do
            if type(a) == "table" and a.id == APP and not listed then
                listed = true
                log("app nuova: phone-kit c'e'")
            end
        end
    elseif msg.t == "gone" then
        if listed and not failed then
            log("app nuova: phone-kit si e' fermato, resta l'app di sempre")
        end
        listed, failed, opened = false, true, nil
        drop()
    elseif not opened then
        return
    elseif msg.t == "frame" then
        picture(msg.path, msg.seq)
    elseif msg.t == "exit" and msg.app == APP then
        log("app nuova: la pagina non si apre: " .. tostring(msg.why))
        failed, opened = true, nil
        drop()
    elseif msg.t == "emit" and msg.app == APP then
        if msg.name == "pronta" then
            ready, sent = true, {}
        elseif msg.name == "fatto" and type(msg.v) == "number" then
            seen, drawn = msg.v, true
            if seen >= n then
                waiting = nil
            end
        end
    end
end

function M.start(say: (string) -> ())
    log = say
    local e = events()
    if e and not asked then
        asked = true
        pcall(e.on, "phone_kit.host", heard)
    end
end

-- the page can be used, or at least tried
function M.usable(): boolean
    return listed and not failed
end

-- every tick, also with the phone away
function M.tick(t: number)
    if t - now > 1 then -- the game was paused or loading: that time does not count as silence
        opened = if opened then opened + (t - now) else nil
        waiting = if waiting then waiting + (t - now) else nil
    end
    now = t
    for i = #leaving, 1, -1 do
        local l = leaving[i]
        if t >= l.at then
            l.at, l.times = t + 0.5, l.times + 1
            if release(l.f) or l.times >= 20 then
                table.remove(leaving, i)
            end
        end
    end
    if asked and not listed and not failed and hellos < 6 and t >= nextHello then -- without phone-kit nobody answers
        hellos, nextHello = hellos + 1, t + 10
        send({ t = "hello" })
    end
    local empty = opened and #frames == 0 and t - opened > PATIENCE
    if empty or (opened and waiting and t - waiting > SILENCE) then
        log(if empty then "app nuova: nessuna immagine in " .. PATIENCE .. " secondi, resta l'app di sempre" else "app nuova: la pagina non risponde, resta l'app di sempre")
        failed = true
        M.close()
    end
end

function M.open()
    if not opened then
        opened, ready, sent, drawn, black, waiting = now, false, {}, false, false, nil
        send({ t = "open", app = APP })
    end
end

function M.close()
    black = false
    if opened then
        opened, ready, waiting = nil, false, nil
        send({ t = "close" })
        drop()
    end
end

-- a table as text, always in the same order: only to know whether it changed
local function print_(v: any): string
    if type(v) ~= "table" then
        return tostring(v)
    end
    local keys = {}
    for k in v do
        table.insert(keys, k)
    end
    table.sort(keys, function(a, b)
        return if type(a) == type(b) then (a :: any) < (b :: any) else type(a) == "number"
    end)
    for i, k in keys do
        keys[i] = tostring(k) .. "=" .. print_(v[k])
    end
    return "{" .. table.concat(keys, ";") .. "}"
end

-- gives the page a part of the state, when it changed. True when it was sent
function M.give(part: string, v: any): boolean
    if not ready then
        return false
    end
    local s = print_(v)
    if sent[part] == s then
        return false
    end
    sent[part] = s
    n += 1
    waiting = waiting or now
    event("stato", { n = n, parte = part, v = v })
    return true
end

function M.scroll(step: number)
    if ready then
        event("scorri", step)
    end
end

-- from now on what the page shows is for Jason only
function M.secret()
    black = true
end
function M.isSecret(): boolean
    return black
end

-- the picture to draw, or nil while there is none
function M.frame(): any
    return frames[#frames]
end

function M.unload()
    M.close()
    for _, l in leaving do
        release(l.f)
    end
    leaving = {}
end

return M
