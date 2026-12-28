--!strict
-- The police leave the player alone, in the gear or during an operation (called every half second).
-- SET_POLICE_IGNORE_PLAYER only covers the wanted system: an officer who sees a drawn gun still aims and shoots. So:
--   - the ignore flag and the empty stars are repeated, because the game can reset them;
--   - outside the fight (and in the fight too, once it proves necessary) stars are capped at 0 and your actions are no crime;
--   - officers on foot near you stop reacting on their own; at the hideout they are sent against the gang;
--   - whoever is fighting you is stopped at once.
-- Everything is put back when the protection ends.
local M = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'

local VICINO = 45 -- metri: gli agenti a piedi entro questa distanza non reagiscono da soli
local LASCIA = 60 -- metri: oltre questa distanza un agente torna a reagire da solo
local PORTATA = 100 -- metri: un criminale piu' lontano di cosi' dall'agente non e' un bersaglio
local RIPETI = 6 -- secondi tra due ordini allo stesso agente

local K: any = nil -- log, vicini, criminali, pos, esiste, morto, giu, a_terra, nostro
local chi: string? = nil -- chi e' protetto: Jason e Lucia sono due personaggi diversi
local max0: number? = nil -- massimo di stelle del gioco, mentre lo teniamo a zero
local forte_op: any = nil -- l'operazione in cui la polizia se l'e' presa con te: da li' in poi niente stelle nemmeno nella lotta
local bloccati: { [string]: boolean } = {}
local ordini: { [string]: number } = {} -- secondi dall'ultimo ordine
local fermati = 0
local vicini_op: any, vicini_n = nil, 0 -- agenti fuori contea scritti nel log, per operazione
local COVO, RIGHE = 250, 20 -- metri dal covo; righe per operazione

local function n(name: string, sig: string, ...): (boolean, any)
    return Nativi.prova(name, sig, ...)
end

local function si(name: string, sig: string, ...): boolean
    local ok, r = n(name, sig, ...)
    return ok and r == true
end

local function in_auto(h: string): boolean
    return si("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", h, false, false, false)
end

function M.inizia(k: any)
    K = k
end

-- niente stelle possibili: massimo a zero, e quello che fai non e' un reato
local function chiudi_stelle(p: string, on: boolean)
    if on then
        if max0 == nil then
            local ok, m = n("PLAYER::GET_MAX_WANTED_LEVEL", "->i32")
            max0 = if ok and type(m) == "number" and m > 0 then m else 5
            K.log("polizia: stelle bloccate a zero")
        end
        n("PLAYER::SET_MAX_WANTED_LEVEL", "i32->", 0)
        n("LAW::_SET_WANTED_ACTION_IGNORED_FOR_PED", "h,b->", p, true)
    elseif max0 then
        n("PLAYER::SET_MAX_WANTED_LEVEL", "i32->", max0)
        if K.esiste(p) then
            n("LAW::_SET_WANTED_ACTION_IGNORED_FOR_PED", "h,b->", p, false)
        end
        max0 = nil
    end
end

local function libera(h: string)
    bloccati[h], ordini[h] = nil, nil
    if K.esiste(h) then
        n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, false)
    end
end

function M.spegni()
    local p = chi
    if not p then
        return
    end
    chiudi_stelle(p, false)
    if K.esiste(p) then
        n("PLAYER::SET_POLICE_IGNORE_PLAYER", "h,b->", p, false)
    end
    for h in bloccati do
        libera(h)
    end
    bloccati, ordini, chi = {}, {}, nil
    K.log(string.format("polizia: torna normale (agenti fermati: %d)", fermati))
    fermati = 0
end

local function piu_vicino(h: string, gang: { string }): string?
    local x, y = K.pos(h)
    local meglio, d = nil, PORTATA
    for _, g in gang do
        local gx, gy = K.pos(g)
        if x and gx and K.esiste(g) and not K.giu(g) then
            local dg = math.sqrt((gx - x) ^ 2 + (gy - y) ^ 2)
            if dg < d then
                meglio, d = g, dg
            end
        end
    end
    return meglio
end

-- fuori dalla contea di Hargrove: la prova in gioco deve dire se gli agenti dei vicini lasciano davvero stare Jason
local function scrivi_vicino(h: string, op: any, cosa: string)
    local c = op and op.covo
    local x, y = K.pos(h)
    if not c or c.contea ~= "fuori" or not x or math.sqrt((x - c.x) ^ 2 + (y - c.y) ^ 2) > COVO then
        return
    end
    if vicini_op ~= op then
        vicini_op, vicini_n = op, 0
    end
    vicini_n += 1
    if vicini_n <= RIGHE then
        local ok, m = n("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        K.log(string.format("polizia: fuori contea, agente %s %s, %s, fase %s", if ok then tostring(m) else "?", cosa, c.nome, tostring(op.fase)))
    end
end

function M.passo(p: string, op: any, serve: boolean, px: number, py: number, dt: number)
    if chi and (not serve or chi ~= p) then
        M.spegni()
    end
    if not serve then
        return
    end
    if not chi then
        chi = p
        K.log("polizia: ti ignora")
    end
    -- nella lotta le stelle restano possibili (e tolte subito): puo' essere quello che fa arrivare la polizia
    local lotta = op ~= nil and (op.fase == "pronti" or op.fase == "assalto")
    local ok, w = n("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", p)
    if ok and type(w) == "number" and w > 0 then
        K.log(string.format("polizia: avevi %d stelle, tolte", w))
        n("PLAYER::CLEAR_PLAYER_WANTED_LEVEL", "h->", p)
    end
    n("PLAYER::SET_POLICE_IGNORE_PLAYER", "h,b->", p, true)

    -- chi si e' allontanato, o e' salito in auto, torna a fare come gli dice il gioco
    for h in table.clone(bloccati) do
        local x, y = K.pos(h)
        if not K.esiste(h) or x == nil or math.sqrt((x - px) ^ 2 + (y - py) ^ 2) > LASCIA or in_auto(h) then
            libera(h)
        end
    end

    local gang: { string }? = nil
    for _, h in K.vicini(p) do
        if h == p or not K.esiste(h) or K.morto(h) or K.nostro(h) or not si("PED::_IS_PED_A_COP", "h->b", h) then
            continue
        end
        local contro = si("PED::IS_PED_IN_COMBAT", "h,h->b", h, p)
        local x, y = K.pos(h)
        local a_piedi = not in_auto(h)
        local vicino = x ~= nil and math.sqrt((x - px) ^ 2 + (y - py) ^ 2) < VICINO
        local steso = false -- ce l'ha con uno gia' fuori combattimento, ma vivo
        for _, g in if op and a_piedi then K.a_terra() else {} do
            steso = steso or si("PED::IS_PED_IN_COMBAT", "h,h->b", h, g)
        end
        if not contro and not steso and not (a_piedi and vicino) then
            continue -- chi arriva in auto o e' lontano fa quello che gli dice il gioco
        end
        if a_piedi and vicino and not bloccati[h] then
            bloccati[h] = true
            n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, true)
            scrivi_vicino(h, op, "reso amico")
        end
        ordini[h] = (ordini[h] or RIPETI) + dt
        if contro then
            scrivi_vicino(h, op, "ce l'aveva con Jason, fermato")
            fermati += 1
            if fermati <= 20 then
                K.log("polizia: un agente ce l'aveva con te: fermato")
            end
            if op then
                forte_op = op
            end
            n("TASK::CLEAR_PED_TASKS", "h,b->", h, true)
            ordini[h] = RIPETI
        end
        if steso then
            n("TASK::CLEAR_PED_TASKS", "h,b->", h, true)
            ordini[h] = RIPETI
        end
        if op and op.fase == "assalto" and ordini[h] >= RIPETI then -- mai prima del primo sparo
            ordini[h] = 0
            gang = gang or K.criminali(p, op.covo)
            local g = piu_vicino(h, gang :: { string })
            if g and g ~= p and not si("PED::IS_PED_IN_COMBAT", "h,h->b", h, g) then
                n("TASK::TASK_COMBAT_PED", "h,h,u32,i32,i32,i32->", h, g, 0, 16, 6000, 0)
            end
        end
    end
    chiudi_stelle(p, not lotta or forte_op == op)
end

return M
