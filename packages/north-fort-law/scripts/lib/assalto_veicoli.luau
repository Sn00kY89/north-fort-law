--!strict
-- Finds again what the script asks the game to create: VISE::_CREATE_VEHICLE gives no handle back.
-- Two sources: the game's own search around a point (any distance), then the list of what is near the player (it stops at 50-66 m, 32 entries).
-- A car or a person asked for and never seen is remembered without a time limit: nobody asks for a second one until it turns up,
-- or until the player has stood next to an empty place.
local M: any = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'

local VUOTO = string.rep("\0", 16)
M.VICINO = 50 -- metri da Jason: fin qui l'elenco dei vicini arriva di sicuro
local TIPI = { persona = 1, auto = 2 }
local PRENDI = { persona = "MISC::_GET_PED_FROM_INDEXED_ITEM", auto = "MISC::_GET_VEHICLE_FROM_INDEXED_ITEM" }
local PAUSA = 0.3 -- secondi tra una ricerca nel punto e l'altra
local RECENTE = 30 -- secondi in cui puo' ancora arrivare da sola

local K: any = nil -- { log, annuncia }
local tempo, ultima, giro = 0, -1, 0
local spento, guasti = false, 0 -- la ricerca nel punto non risponde
local cieca = false -- risponde, ma non ha visto un'auto creata
local attese: { any } = {} -- { chi, tipo, nome, modello, x, y, z, escluse, aspettata, t, qui, h }
-- [chi] = { mia(h) = gia' dei suoi, trovata(e) = "tieni" se la usera', altro = tolta dall'elenco }
M.serve = {} :: { [string]: any }

local function log(t: string)
    if K then
        K.log("veicoli: " .. t)
    end
end
local function call(nome: string, firma: string, ...): (boolean, any, any, any)
    if K and K.annuncia then
        K.annuncia("veicoli", nome)
    end
    return Nativi.prova(nome, firma, ...)
end
local function esiste(h: any): boolean
    if type(h) ~= "string" or h == VUOTO or vise.native.handle_valid(h) ~= true then
        return false
    end
    local ok, si = call("ENTITY::DOES_ENTITY_EXIST", "h->b", h)
    return ok and si == true
end
local function di_tipo(h: string, tipo: string): boolean
    local ok, t = call("ENTITY::GET_ENTITY_TYPE", "h->u32", h)
    return ok and t == TIPI[tipo]
end
local function lontano(h: string, x: number, y: number): number
    local ok, a, b = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
    if not ok or type(a) ~= "number" or a ~= a then
        return math.huge
    end
    return math.sqrt((a - x) ^ 2 + ((b :: any) - y) ^ 2)
end
-- lo stesso, ma chi sta sotto un tetto non e' vicino al tetto: l'elenco dei vicini non ci arriva
local function lontano3(h: string, x: number, y: number, z: number): number
    local ok, _, _, c = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
    local d = lontano(h, x, y)
    return if ok and type(c) == "number" and math.abs(c - z) > 20 then math.sqrt(d ^ 2 + (c - z) ^ 2) else d
end
local function modello(h: string): string
    local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
    if not ok or m == nil then
        return "?"
    end
    local s = string.upper((string.gsub(tostring(m), "^0[xX]", "")))
    return "0x" .. string.rep("0", 16 - #s) .. s
end

---------------------------------------------------------------- le due fonti

local elenco_out = buffer.create(16)
-- l'elenco che il gioco tiene delle persone o dei veicoli vicini: si copia la memoria nello stesso giro e si tengono i riferimenti veri
-- Il secondo valore: l'elenco e' pieno (32), quindi chi manca puo' esserci lo stesso
function M.vicini(p: string, tipo: "persona" | "auto"): ({ string }?, boolean)
    buffer.fill(elenco_out, 0, 0)
    local ok = if tipo == "auto" then call("PED::GET_PED_NEARBY_VEHICLES", "h,buf->", p, elenco_out)
        else call("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", p, elenco_out, -1)
    if not ok then
        return nil, false
    end
    local addr = buffer.readu32(elenco_out, 4) * 4294967296 + buffer.readu32(elenco_out, 0)
    local mem = if addr >= 65536 then vise.memory.read(addr, 1024) or vise.memory.read(addr, 256) else nil
    if mem == nil then
        return nil, false
    end
    local pieno = buffer.readu32(mem, 8) >= 32 -- quanti sono (entity-lifecycle di VISE)
    local l: { string }, gia: { [string]: boolean } = {}, { [p] = true }
    for off = 0, buffer.len(mem) - 16, 8 do
        local h = buffer.readstring(mem, off, 16)
        if not gia[h] then
            gia[h] = true
            if esiste(h) and di_tipo(h, tipo) then
                table.insert(l, h)
            end
        end
    end
    return l, pieno or #l >= 32
end

-- Come dice il manuale di VISE (luau-cookbook, _CREATE_VEHICLE). L'ordine dei parametri che il manuale non scrive e' stato letto nel
-- gioco 1.0.2.1: _GET_ENTITIES_NEAR_POINT(punto, raggio, insieme, tipo), GET_INDEXED_ITEM_IN_ITEMSET(indice da 0, insieme).
-- L'insieme si crea e si distrugge sempre nello stesso giro. nil = non letto; il secondo valore dice di riprovare tra poco
local function nel_punto(tipo: string, x: number, y: number, z: number, raggio: number): ({ string }?, boolean)
    if spento then
        return nil, false
    elseif tempo - ultima < PAUSA then
        return nil, true
    end
    ultima = tempo
    local ok, insieme = call("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
    if ok and type(insieme) == "number" and insieme ~= 0 and insieme ~= -1 then
        local l: { string }, gia: { [string]: boolean } = {}, {}
        local bene, err = pcall(function()
            local ok1, valido = call("ITEMSETS::IS_ITEMSET_VALID", "i32->b", insieme)
            assert(ok1 and valido == true, "insieme non valido")
            local ok2, quanti = call("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, raggio, insieme, TIPI[tipo])
            assert(ok2 and type(quanti) == "number", quanti)
            local ok3, lungo = call("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", insieme)
            assert(ok3 and type(lungo) == "number", lungo)
            for i = 0, math.min(lungo, 256) - 1 do
                local ok4, voce = call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, insieme)
                assert(ok4 and type(voce) == "number", voce)
                local ok5, h = call(PRENDI[tipo], "i32->h", voce)
                assert(ok5, h)
                if type(h) == "string" and not gia[h] and esiste(h) and di_tipo(h, tipo) then
                    gia[h] = true
                    table.insert(l, h)
                end
            end
        end)
        local tolto, perche = call("ITEMSETS::DESTROY_ITEMSET", "i32->", insieme)
        if not tolto then
            spento = true -- mai lasciarne in giro
            log("ricerca nel punto spenta, insieme non distrutto: " .. tostring(perche))
        end
        if bene then
            guasti = 0
            return l, false
        end
        insieme = err
    end
    guasti += 1
    if guasti == 3 then
        spento = true
    end
    log("ricerca nel punto non riuscita (" .. guasti .. "): " .. tostring(insieme) .. (if spento then ", spenta" else ""))
    return nil, not spento
end

-- la ricerca nel punto risponde, e finora ha visto quello che si e' creato
function M.affidabile(): boolean
    return not spento and not cieca
end
-- una cosa creata li' si ritroverebbe?
function M.raggiungibile(p: string, x: number, y: number): boolean
    return M.affidabile() or lontano(p, x, y) <= M.VICINO - 2
end

-- Quelli che ci sono attorno al punto. q = { tipo, x, y, z, modello (nil = qualunque) }.
-- Torna l'elenco { h, d (dal punto), fonte }, dal piu' vicino, oppure nil se nessuna fonte ha risposto; poi se conviene riprovare;
-- poi se chi non c'e' nell'elenco non c'e' davvero
function M.lista(q: any, raggio: number, p: string?): ({ any }?, boolean, boolean)
    local l: { any }, gia: { [string]: boolean } = {}, {}
    local function metti(hh: { string }, fonte: string)
        for _, h in hh do
            if not gia[h] and h ~= p and (q.modello == nil or modello(h) == q.modello) then
                gia[h] = true
                local d = lontano(h, q.x, q.y)
                if d <= raggio then
                    table.insert(l, { h = h, d = d, fonte = fonte })
                end
            end
        end
    end
    local punto, aspetta = nel_punto(q.tipo, q.x, q.y, q.z, raggio + 1)
    if punto then
        metti(punto, "nel punto")
    end
    local vicini: { string }?, pieno = nil, false
    if p and lontano3(p, q.x, q.y, q.z) <= M.VICINO then
        vicini, pieno = M.vicini(p, q.tipo)
        if vicini then
            metti(vicini, "tra i vicini")
        end
    end
    table.sort(l, function(a, b)
        return a.d < b.d
    end)
    return if punto or vicini then l else nil, aspetta, (punto ~= nil and not cieca) or (vicini ~= nil and not pieno)
end
-- il piu' vicino che non c'era gia' e non e' gia' dei nostri; il secondo valore: se manca, non c'e' davvero
local function nuovo(e: any, raggio: number, p: string?): (any, boolean)
    local l, _, certo = M.lista(e, raggio, p)
    local s = M.serve[e.chi]
    for _, c in l or {} do
        local suo = e.escluse[c.h] == true or (s ~= nil and s.mia(c.h))
        for _, a in attese do
            suo = suo or (a ~= e and a.h == c.h)
        end
        if not suo then
            return c, true
        end
    end
    return nil, certo
end

---------------------------------------------------------------- quello che si e' chiesto al gioco

-- q = { chi, tipo, nome, modello, x, y, z, escluse }: da segnare quando il gioco accetta la richiesta
function M.chiesta(q: any): any
    local e = { chi = q.chi, tipo = q.tipo, nome = q.nome, modello = q.modello, x = q.x, y = q.y, z = q.z, escluse = q.escluse or {},
        aspettata = true, t = 0, qui = 0 }
    table.insert(attese, e)
    return e
end
local function togli(e: any)
    local i = table.find(attese, e)
    if i then
        table.remove(attese, i)
    end
end
local function trovata(e: any, c: any, p: string?)
    if c.fonte == "nel punto" then
        cieca = false
    end
    log(string.format("%s: trovata %s, a %.1f m da dove si voleva e %.0f da Jason", e.nome, c.fonte, c.d,
        if p then lontano(p, e.x, e.y) else -1))
end
-- cercala adesso: il riferimento, o nil
function M.cerca(e: any, raggio: number, p: string?): string?
    local c = nuovo(e, raggio, p)
    if not c or (e.vuota and not e.vuota(c.h)) then
        return nil
    end
    trovata(e, c, p)
    togli(e)
    return c.h
end
-- arrivata per un'altra strada
M.arrivata = togli
-- Non la si aspetta piu', ma puo' esserci. scaduta = il tempo e' passato tutto: la ricerca nel punto non l'ha vista
function M.persa(e: any, scaduta: boolean?)
    if not table.find(attese, e) then
        return
    end
    e.aspettata, e.t, e.qui, e.vuota = false, 0, 0, nil
    if scaduta and e.tipo == "auto" and not spento and not cieca then
        cieca = true
        log("la ricerca nel punto non vede quello che si crea: d'ora in poi solo da vicino")
    end
    log(e.nome .. ": non vista, la cerco ancora quando Jason e' vicino")
end
-- quella chiesta prima e non ancora ritrovata (h = ritrovata, da adottare). q = il posto dove serve adesso: una rimasta a piu' di 300 metri non c'entra
function M.sospesa(chi: string, nome: string, q: any?): any
    for _, e in attese do
        if e.chi == chi and e.nome == nome and not e.aspettata and not (q and math.sqrt((q.x - e.x) ^ 2 + (q.y - e.y) ^ 2) > 300) then
            return e
        end
    end
    return nil
end
function M.adottata(e: any)
    togli(e)
end
-- puo' ancora arrivare qualcosa di suo (di quel modello)?
function M.recente(chi: string, m: string?): boolean
    for _, e in attese do
        if e.chi == chi and not e.h and (e.aspettata or e.t < RECENTE) and (m == nil or e.modello == m) then
            return true
        end
    end
    return false
end

local function vuota(h: string): boolean
    for posto = -1, 3 do
        local ok, g = call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", h, posto)
        if not ok or esiste(g) then
            return false
        end
    end
    return true
end
M.vuota = vuota

-- Un'auto chiesta alla coda del gioco non risulta di questo script: DELETE_VEHICLE allora azzera il riferimento e non toglie niente
-- (visto in gioco il 24 e il 25/12), e va svuotata prima. Prima la si prende, come fa assalto_incontro. Dice se adesso e' nostra
local function prendi(h: string): boolean
    local function nostra(protetta: boolean?): boolean
        if protetta ~= nil then
            call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, protetta, true)
        end
        local ok, si = call("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT", "h->b", h)
        return ok and si == true
    end
    if nostra(true) then
        return true
    end
    nostra(false)
    if nostra(true) then
        return true
    end
    call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(h))
    return nostra(true)
end

-- il secondo valore: le risposte del gioco, per il log
-- Solo auto: prendere una persona di tipo 8 ha chiuso il gioco a Kerosene
function M.togli_auto(h: string): (boolean, string)
    if not di_tipo(h, "auto") then
        return false, "non e' un'auto"
    end
    local nostra = prendi(h)
    local fatto = "non tolta: non protetta"
    -- su un'auto non protetta DELETE_VEHICLE puo' chiudere il gioco (VISE)
    local ok, protetta = call("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", h)
    if ok and protetta == true then
        local ok1, err1 = call("VEHICLE::DELETE_VEHICLE", "buf->", buffer.fromstring(h))
        fatto = "DELETE_VEHICLE " .. (if ok1 then "ok" else tostring(err1))
        if esiste(h) then -- come fa Kerosene
            local ok2, err2 = call("ENTITY::DELETE_ENTITY", "buf->", buffer.fromstring(h))
            fatto ..= ", c'e' ancora, DELETE_ENTITY " .. (if ok2 then "ok" else tostring(err2))
        end
    end
    return nostra, string.format("presa %s, protetta %s, %s, %s", if nostra then "si" else "no", if ok then tostring(protetta) else "non letta", fatto,
        if esiste(h) then "c'e' ancora" else "sparita")
end

-- l'auto che non se ne va: senza protezione il gioco la toglie da solo quando sei lontano
function M.libera(h: string)
    if esiste(h) then
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, false, true)
        call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(h))
    end
end

-- a ogni giro. Le perse si cercano per mezzo minuto da ovunque, poi solo quando Jason e' vicino al posto
function M.passo(dt: number, p: string?)
    tempo += dt
    giro += dt
    if giro < 0.5 or #attese == 0 then
        return
    end
    local d = giro
    giro = 0
    local aspetta = false
    for i = #attese, 1, -1 do
        local e = attese[i]
        aspetta = aspetta or e.aspettata
        if e.aspettata then
            continue
        end
        e.t += d
        if e.h then
            local s = M.serve[e.chi]
            if not esiste(e.h) or not s or s.trovata(e) ~= "tieni" then
                table.remove(attese, i)
            end
        end
    end
    if aspetta or not p then
        return -- la ricerca serve a chi sta arrivando
    end
    local scelta: any = nil
    for _, e in attese do
        e.da = lontano3(p, e.x, e.y, e.z)
        if not e.h and (e.da <= M.VICINO or e.t <= RECENTE) and (scelta == nil or (e.giro or 0) < (scelta.giro or 0)) then
            scelta = e
        end
    end
    local e = scelta
    if not e then
        return
    end
    e.giro = tempo
    local c, letto = nuovo(e, if e.tipo == "auto" then 4 else 2, p)
    if c and (e.tipo ~= "auto" or vuota(c.h)) then
        trovata(e, c, p)
        e.h = c.h
        local s = M.serve[e.chi]
        if not s or s.trovata(e) ~= "tieni" then
            togli(e)
        end
    elseif not c and letto and e.da <= M.VICINO then
        e.qui += 1
        if e.qui >= 10 then
            log(e.nome .. ": li' non c'e', non la cerco piu'")
            togli(e)
        end
    end
end

---------------------------------------------------------------- npc_director di VISE

-- gia' di qualcuno dei nostri moduli, o c'era gia' prima di una richiesta
local function preso(h: string): boolean
    for _, s in M.serve do
        if s.mia(h) then
            return true
        end
    end
    for _, e in attese do
        if e.h == h or e.escluse[h] then
            return true
        end
    end
    return false
end
-- Senza candidati il modulo cercherebbe la persona appena creata con PED::GET_CLOSEST_PED: cosi' usa la nostra ricerca.
-- VISE da' a ogni script la sua macchina e la sua copia dei moduli: gli altri script non se ne accorgono
function M.aggancia(direttore: any)
    direttore.hooks.find_spawned_ped = function(x: number, y: number, z: number, raggio: number, m: string): string?
        local s = string.upper((string.gsub(m, "^0[xX]", "")))
        local ok, p = call("PLAYER::PLAYER_PED_ID", "->h")
        local q = { tipo = "persona", modello = "0x" .. string.rep("0", 16 - #s) .. s, x = x, y = y, z = z }
        for _, c in M.lista(q, raggio, if ok and esiste(p) then p else nil) or {} do
            if not preso(c.h) then
                return c.h
            end
        end
        return nil
    end
end

---------------------------------------------------------------- caricamento

function M.inizia(k: any)
    K = k
end
-- per vise.hot: anche quelle in arrivo, la versione nuova non puo' piu' aspettarle
function M.da_passare(): any
    local l = {}
    for _, e in attese do
        table.insert(l, { chi = e.chi, tipo = e.tipo, nome = e.nome, modello = e.modello, x = e.x, y = e.y, z = e.z, escluse = e.escluse, h = e.h })
    end
    return { attese = l, cieca = cieca }
end
function M.riprendi(prima: any)
    cieca = cieca or prima.cieca == true
    for _, q in prima.attese do
        local gia = false
        for _, e in attese do
            gia = gia or (e.nome == q.nome and e.x == q.x and e.y == q.y)
        end
        if not gia then
            local e = M.chiesta(q)
            e.aspettata, e.h = false, q.h
        end
    end
end

return M
