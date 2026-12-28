--!strict
-- The base as a home: its doors stay unlocked and the people around leave you alone.
--   Doors: found with rays from where you stand (menu F4, only on request, on foot), then kept unlocked while you are near.
--   Neighbours: near the locker, and never during a fight at a hideout, you are not a trespasser nor a suspect, and the
--   people around do not react on their own; whoever attacks you anyway is stopped. All of it is undone when you leave.
-- Door calls proven in game on other doors (camion.luau, Florinida's gate); the neighbours' part has yet to be proven.
local M = {}
local Nativi = require("assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'

local PORTA = 4 -- metri: le porte da sbloccare sono quelle a portata di mano
local PORTE_VIA = 45 -- metri: oltre, la porta torna al gioco
local PORTA_MISSIONE = 10 -- metri: in missione torna al gioco solo da qui in la', per non chiuderti dentro
local DENTRO, FUORI = 25, 35 -- metri dal cassettone o dallo spogliatoio, il piu' vicino
local RAGGI = 216
local ALTEZZE = { -0.4, 0.3, 1.0 }

local TRANQUILLI = {
    { "PED::_SET_ROBBERY_IGNORES_PED", "furto" },
    { "LAW::_SUPPRESS_LAW_DETECTION_FOR_PED", "legge" },
    { "LAW::_SUPPRESS_WITNESSES_FOR_PED", "testimoni" },
    { "LAW::_SUPPRESS_WITNESS_REPORTS_FOR_PED", "denunce" },
}

local K: any = nil -- log, D, salva, avviso, valido, esiste, morto, pos, vicini, nostro
local giro: any = nil -- lettura in corso: { x, y, z, i, visti, porte }
local chieste: { [string]: number } = {} -- quante volte si e' chiesto lo sblocco; 100 = aperta
local chi: string? = nil -- chi e' di casa adesso
local LASCIA = 40 -- metri dallo stesso punto: oltre, un vicino torna a reagire da solo
local calmi: { [string]: boolean } = {} -- vicini che adesso non reagiscono da soli
local n_calmi = 0
local fermi: { [string]: boolean } = {} -- quelli che ti attaccavano lo stesso
local n_fermi = 0
local attorno: { string } = {} -- vicini dell'ultima lettura
local abusivo: boolean? = nil

local function n(name: string, sig: string, ...): (boolean, any, any)
    return Nativi.prova(name, sig, ...)
end

local function si(name: string, sig: string, ...): boolean
    local ok, r = n(name, sig, ...)
    return ok and r == true
end

local function lontano(ax: number, ay: number, bx: number, by: number): number
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

function M.inizia(k: any)
    K = k
    K.D.porte = K.D.porte or {} -- { { id, x, y } }
end

---------------------------------------------------------------- porte

local function rendi(id: string)
    if chieste[id] then
        chieste[id] = nil
        n("OBJECT::_CLEAR_DOOR_FLAGS_REQUEST", "u64,b->", id, true)
        K.log("porta: ridata al gioco " .. id)
    end
end

-- dal menu F4: cerca le porte attorno a te
function M.cerca(p: string)
    if giro then
        return
    end
    local x, y, z = K.pos(p)
    if x == nil or not si("PED::IS_PED_ON_FOOT", "h->b", p) then
        K.avviso("porta_a_piedi")
        return
    end
    giro = { x = x, y = y, z = z, i = 0, visti = {}, porte = {} }
    K.avviso("porta_cerco")
end

local function fine_giro()
    local g = giro
    giro = nil
    local nuove = 0
    for _, t in g.porte do
        local gia = false
        for _, v in K.D.porte do
            gia = gia or v.id == t.id
        end
        if not gia then
            nuove += 1
            table.insert(K.D.porte, t)
        end
    end
    K.log(string.format("porte: %d vicine, %d nuove", #g.porte, nuove))
    if #g.porte == 0 then
        K.avviso("porta_nessuna")
        return
    end
    if nuove == 0 then -- gia' tue: le restituisci
        for _, t in g.porte do
            for i = #K.D.porte, 1, -1 do
                if K.D.porte[i].id == t.id then
                    table.remove(K.D.porte, i)
                end
            end
            rendi(t.id)
        end
        K.salva()
        K.avviso("porta_ridata")
        return
    end
    K.salva()
    K.avviso("porta_ok")
end

local function guarda(g: any, e: string)
    if not K.valido(e) or g.visti[e] then
        return
    end
    g.visti[e] = true
    -- la domanda "che porta sei" si fa solo a una porta: su altri oggetti non e' sicura
    if not si("ENTITY::IS_ENTITY_AN_OBJECT", "h->b", e) or not si("OBJECT::_IS_PROP_A_DOOR", "h->b", e) then
        return
    end
    local x, y = K.pos(e)
    if x == nil or lontano(x, y, g.x, g.y) > PORTA then
        return
    end
    local ok, id = n("OBJECT::_GET_DOOR_FROM_ENTITY", "h->u64", e)
    if not ok or id == nil or id == 0 or not si("OBJECT::_HAS_DOOR_BEEN_REGISTERED", "u64->b", id) then
        K.log("porta senza numero: " .. tostring(id))
        return
    end
    K.log(string.format("porta %s a %.2f, %.2f, chiusa a chiave: %s", tostring(id), x, y,
        tostring(si("OBJECT::_IS_LOCKED_DOOR", "u64->b", id))))
    table.insert(g.porte, { id = tostring(id), x = x, y = y })
end

local function giro_passo(p: string)
    local g = giro
    for _ = 1, 12 do
        local a = math.rad(math.floor(g.i / 3) * 5)
        local su = ALTEZZE[g.i % 3 + 1]
        g.i += 1
        local ok, raggio = n("0x5CE1AA79C886F927", "v3,v3,i32,h,i32->i32", g.x, g.y, g.z + su,
            g.x + math.cos(a) * (PORTA + 2), g.y + math.sin(a) * (PORTA + 2), g.z + su, 17, p, 0)
        if ok and type(raggio) == "number" then
            local colpito, dove, normale, chi_e = buffer.create(16), buffer.create(32), buffer.create(32), buffer.create(16)
            local oks, stato = n("0xAEF704E212175383", "i32,buf,buf,buf,buf,b->i32", raggio, colpito, dove, normale, chi_e, false)
            if oks and stato == 2 and buffer.readu8(colpito, 0) ~= 0 then
                guarda(g, buffer.readstring(chi_e, 0, 16))
            end
        end
    end
    if g.i >= RAGGI then
        fine_giro()
    end
end

local function porte_passo(px: number, py: number, missione: boolean)
    for _, t in K.D.porte do
        -- in missione le porte sono della storia: si ridanno appena sei lontano, e non se ne sbloccano altre
        if lontano(px, py, t.x, t.y) > (if missione then PORTA_MISSIONE else PORTE_VIA) then
            rendi(t.id)
        elseif missione then
            continue
        elseif si("OBJECT::_HAS_DOOR_BEEN_REGISTERED", "u64->b", t.id) then
            local chiusa = si("OBJECT::_IS_LOCKED_DOOR", "u64->b", t.id)
            local volte = chieste[t.id] or 0
            if chiusa and volte < 5 then
                chieste[t.id] = volte + 1
                local ok = n("OBJECT::_REQUEST_SET_DOOR_FLAGS", "u64,b,i32,i32,i32->", t.id, true, 1, 0, 0)
                K.log("porta: sblocco chiesto " .. t.id .. (if ok then "" else " (rifiutato)"))
            elseif not chiusa and volte > 0 and volte < 100 then
                chieste[t.id] = 100
                K.log("porta aperta " .. t.id)
            elseif chiusa and volte == 100 then
                chieste[t.id] = 0 -- il gioco l'ha richiusa: si richiede
            end
        end
    end
end

---------------------------------------------------------------- vicini

local function di_casa(on: boolean)
    for _, f in TRANQUILLI do
        local ok, perche = n(f[1], "h,b->", chi, on)
        if not ok then
            K.log("vicini: " .. f[2] .. " non accettato: " .. tostring(perche))
        end
    end
end

local function libera(h: string)
    calmi[h] = nil
    if K.esiste(h) then
        n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, false)
    end
end

local function esci_di_casa()
    if chi and K.esiste(chi) then
        di_casa(false)
    end
    for h in calmi do
        libera(h)
    end
    K.log(string.format("vicini: fuori dalla base (calmati: %d, fermati: %d)", n_calmi, n_fermi))
    chi, calmi, n_calmi, fermi, n_fermi, attorno, abusivo = nil, {}, 0, {}, 0, {}, nil
end

local function descrivi(p: string, h: string): string
    local _, modello = n("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
    local _, rel = n("PED::GET_RELATIONSHIP_BETWEEN_PEDS", "h,h->u32", h, p)
    return string.format("%s rapporto %s", tostring(modello), tostring(rel))
end

-- una volta al secondo: chi c'e' attorno alla base (C, il punto piu' vicino), e i nuovi smettono di reagire da soli prima di prendersela con te
local function leggi_vicini(p: string, C: any, lista: { string })
    attorno = {}
    local visti: { [string]: boolean } = {}
    for _, h in lista do
        local x, y = K.pos(h)
        local d = if x then lontano(x, y, C.x, C.y) else math.huge
        visti[h] = d <= LASCIA
        -- gli agenti li gestisce lo scudo
        if h == p or d >= FUORI or K.morto(h) or K.nostro(h) or si("PED::_IS_PED_A_COP", "h->b", h) then
            continue
        end
        table.insert(attorno, h)
        if not calmi[h] and not K.gang(h) then -- la gang resta com'e': la si ferma solo se ti attacca
            calmi[h] = true
            n_calmi += 1
            n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, true)
        end
    end
    for h in table.clone(calmi) do
        if not visti[h] then
            -- mancare da una lettura non basta: si libera chi e' davvero lontano dalla base, o non c'e' piu'
            local x, y = nil, nil
            if K.esiste(h) then
                x, y = K.pos(h)
            end
            if x == nil or lontano(x, y :: number, C.x, C.y) > LASCIA then
                libera(h)
            end
        end
    end
end

-- le altre volte: solo quelli gia' letti, senza rileggere tutti
local function ferma_chi_attacca(p: string)
    for _, h in attorno do
        if K.esiste(h) and si("PED::IS_PED_IN_COMBAT", "h,h->b", h, p) and not K.morto(h) then
            if not fermi[h] then
                fermi[h] = true
                n_fermi += 1
                K.log("vicini: uno ti attaccava, fermato: " .. descrivi(p, h))
            end
            n("TASK::CLEAR_PED_TASKS", "h,b->", h, true)
        end
    end
end

-- il punto della base piu' vicino a te: cassettone, spogliatoio e taxi possono stare in posti diversi
local function punto_base(px: number, py: number): (any, number)
    local C, d = nil, math.huge
    for _, q in { K.D.spogliatoio or false, K.taxi() or false } :: { any } do
        local dq = if q then lontano(px, py, q.x, q.y) else math.huge
        if dq < d then
            C, d = q, dq
        end
    end
    return C, d
end

-- 4 volte al secondo; leggi = e' il turno della lettura di chi c'e' attorno
local function vicini_passo(p: string, px: number, py: number, calma: boolean, leggi: boolean)
    local C, d = punto_base(px, py)
    if chi and (chi ~= p or not calma or d > FUORI) then
        esci_di_casa()
    end
    if not C or not calma or d > (if chi then FUORI else DENTRO) then
        return
    end
    if chi and not leggi then
        ferma_chi_attacca(p)
        return
    end
    local ora = si("LAW::_IS_TRESPASSING_IN_ANY_AREA", "h,i32->b", p, 0)
    local lista = K.vicini(p)
    if not chi then
        -- com'era prima di toccare qualcosa: serve a capire perche' ce l'hanno con te
        K.log("vicini: sei alla base; abusivo prima: " .. tostring(ora))
        local quanti = 0
        for _, h in lista do
            if h ~= p and quanti < 6 and not K.morto(h) then
                quanti += 1
                K.log("vicini: " .. descrivi(p, h))
            end
        end
        chi = p
        di_casa(true)
        abusivo = ora
    elseif ora ~= abusivo then
        abusivo = ora
        K.log("vicini: abusivo adesso: " .. tostring(ora))
    end
    leggi_vicini(p, C, lista)
end

---------------------------------------------------------------- l'officina della Paradise Taxi

-- Chiesto dall'utente il 27/12, posizioni e modelli letti da lui in gioco: il cancello di rete sparisce, la serranda e' chiusa quando
-- arriva (si entra dalla porta accanto), ma se la apre lui resta aperta. Da quando l'officina e' casa.
local CANCELLO = { x = -2386.75, y = 516.52, z = 2.35, modello = "0x1DBC2E4E45874DBC" } -- prop_am_gate_fencewire_01a
local SERRANDA = { x = -2375.41, y = 493.25, z = 2.35, dir = math.rad(27.5) } -- prop_am_door_roller_02a_4m5x4mxm5
local NASCONDI, MOSTRA = 150, 250 -- metri dal cancello
local CHIUDI, LONTANA = 60, 90 -- metri dalla serranda: si chiude arrivando; da oltre, il prossimo e' un altro arrivo
local PROFONDA, LARGA = 14, 11 -- metri: quanto l'officina va in dentro e ai lati della serranda
local off: any = {} -- { via = cancello nascosto, arrivato = serranda gia' sistemata, prove, gente, attesa }

local function porta_a(q: any, raggio: number): string?
    local ok, id = n("VISE::_DOOR_FIND_NEAREST", "f32,f32,f32,f32->u64", q.x, q.y, q.z, raggio)
    return if ok and type(id) == "string" and string.find(id, "[1-9A-Fa-f]", 3) then id else nil
end
local function stato_porta(id: string): (number?, number)
    local ok, c_e, segni, aperta = Nativi.prova("VISE::_DOOR_GET_INFO", "u64->b,u32,f32,f32", id)
    if ok and c_e == true and type(segni) == "number" and type(aperta) == "number" then
        return segni, aperta
    end
    return nil, 0
end
local function nella_officina(x: number, y: number): boolean
    local dx, dy = x - SERRANDA.x, y - SERRANDA.y
    local fuori = -math.sin(SERRANDA.dir) * dx + math.cos(SERRANDA.dir) * dy -- negativo = dentro
    return fuori < 0.5 and fuori > -PROFONDA and math.abs(math.cos(SERRANDA.dir) * dx + math.sin(SERRANDA.dir) * dy) < LARGA
end
local function cancello(si_: boolean)
    if (off.via == true) == si_ then
        return
    end
    off.via = si_ or nil
    local ok
    if si_ then
        ok = Nativi.severa("ENTITY::CREATE_MODEL_HIDE", "v3,f32,u64,b,b->", CANCELLO.x, CANCELLO.y, CANCELLO.z, 2.0, CANCELLO.modello, false, false)
    else
        ok = Nativi.severa("ENTITY::REMOVE_MODEL_HIDE", "v3,f32,u64,b->", CANCELLO.x, CANCELLO.y, CANCELLO.z, 2.0, CANCELLO.modello, false)
    end
    K.log("officina: cancello " .. (if si_ then "tolto" else "rimesso") .. (if ok then "" else ", RIFIUTATO"))
end
local function serranda_giu(): boolean -- dalla strada non si vede dentro
    local id = porta_a(SERRANDA, 1.5)
    if not id then
        return false
    end
    local segni, aperta = stato_porta(id)
    return segni ~= nil and math.abs(aperta) <= 0.02
end
-- a ogni arrivo si chiude una volta; da li' in poi e' di Jason: se la apre resta aperta. Mai a chiave
local function serranda(p: string, px: number, py: number, d: number, missione: boolean)
    if d > LONTANA then
        off.arrivato, off.prove, off.gia, off.era_giu = nil, nil, true, nil
        return
    elseif off.arrivato or d > CHIUDI then
        return
    elseif not off.gia and not missione then -- partita caricata qui vicino: aperta l'ha lasciata il gioco, non lui (utente, 28/12). Si chiude una volta,
        -- a mondo caricato, se non ci sta passando sotto
        if not K.calmo() or d < 5 then
            local id = porta_a(SERRANDA, 1.5)
            local segni, aperta = nil, 0
            if id then
                segni, aperta = stato_porta(id)
            end
            if segni and math.abs(aperta) <= 0.02 then
                off.era_giu = true
            elseif segni and off.era_giu and d < 8 then -- era chiusa, e lui e' li': l'ha aperta lui
                off.arrivato = true
            end
            return
        end
    elseif missione or d < 10 or nella_officina(px, py) then -- gia' li' davanti (puo' averla aperta lui, o ci sta passando) o dentro: resta com'e'
        off.arrivato = true
        return
    end
    local id = porta_a(SERRANDA, 1.5)
    local segni, aperta = nil, 0
    if id then
        segni, aperta = stato_porta(id)
    end
    if not segni then -- non ancora caricata
        if d < 20 and not off.cercata then
            off.cercata = true
            K.log("officina: serranda non trovata, porta " .. tostring(id))
        end
        return
    end
    off.prove = (off.prove or 0) + 1
    local chiusa = math.abs(aperta) <= 0.02
    if chiusa or off.prove > 10 then
        off.arrivato = true
        K.log(string.format("officina: serranda %s %s all'arrivo, segni %08X, aperta %.2f, prove %d", tostring(id),
            if chiusa then "chiusa" else "NON SI CHIUDE", segni, aperta, off.prove - 1))
        return
    end
    n("OBJECT::_SET_DOOR_OPEN_RATIO", "u64,f32,b,i32->", id, 0, false, 2)
end
-- I due taxi parcheggiati davanti alla serranda (posizioni dell'utente, 27/12): si tolgono a ogni arrivo, da 60 a 150 metri, o piu' vicino solo se
-- Jason non li inquadra. Solo quel modello, fermo proprio li', col baule vuoto e nessuno dentro, del gioco (tipo 1-6 e 8, come in
-- assalto_ritiro.luau), e mai l'ultima auto di Jason. Il gioco puo' rimetterli: il prossimo arrivo si ripete
-- Dal 28/12 anche quello dentro l'officina (chiesto dall'utente): ci entra lui con la sua auto, e la refurtiva si deposita col tasto. Puo' essere anche
-- il minivan, e li' lascia il posto con un po' di gioco. Mai se ci si e' vista l'auto di Jason (K.sua: vale anche dopo un riavvio)
local TAXI_G2, MINIVAN = "0xBF0A70C52349C98F", "0xAFB9906D03F76A66"
type Gruppo = { nome: string, posti: { any }, modelli: { [string]: boolean }, accanto: number }
local FUORI_TAXI: Gruppo = { nome = "taxi parcheggiato", posti = { { x = -2376.25, y = 499.26, z = 3.0 }, { x = -2373.87, y = 500.57, z = 3.0 } }, modelli = { [TAXI_G2] = true }, accanto = 1.2 }
local DENTRO_TAXI: Gruppo = { nome = "taxi dentro", posti = { { x = -2374.21, y = 486.15, z = 3.0 } }, modelli = { [TAXI_G2] = true, [MINIVAN] = true }, accanto = 2.5 }
local INVENTARIO = "0xE4281958371DFEEC" -- inventario di un veicolo (-1 = vuoto), come in assalto_ritiro.luau
local LONTANO_DA, LONTANO_A, NASCOSTI = 60, 150, 12
local PROVE = 4
-- un taxi preso per toglierlo e rimasto li' torna del gioco, se non si riprova subito
local function molla(e: any)
    if e.presa then
        K.veicoli().libera(e.presa)
        e.presa = nil
    end
end
local function molla_tutti()
    for _, g in { FUORI_TAXI, DENTRO_TAXI } do
        for _, e in off[g.nome] and off[g.nome].taxi or {} do
            molla(e)
        end
    end
end
local function del_gruppo(gruppo: Gruppo, h: string): boolean
    local ok, m = n("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
    return ok and gruppo.modelli["0x" .. string.sub(string.upper(tostring(m)), 3)] == true
end
local function parcheggiati(gruppo: Gruppo, p: string, px: number, py: number)
    local Veicoli = K.veicoli()
    local PARCHEGGIATI = gruppo.posti
    local st = off[gruppo.nome] or { taxi = {} }
    off[gruppo.nome] = st
    local v = st.taxi
    local ultimo = PARCHEGGIATI[#PARCHEGGIATI]
    local C = { tipo = "auto", x = (PARCHEGGIATI[1].x + ultimo.x) / 2, y = (PARCHEGGIATI[1].y + ultimo.y) / 2, z = 3.0 }
    local dc, l, certo = lontano(px, py, C.x, C.y), nil, false -- una ricerca sola: Veicoli non ne fa due di fila
    st.riposo = if (st.riposo or 0) > 0 then st.riposo - 1 else nil
    if st.riposo then
        return
    elseif dc <= LONTANO_A and dc >= NASCOSTI and not (v[1] and v[1].fatto and v[#PARCHEGGIATI] and v[#PARCHEGGIATI].fatto) then
        local _
        l, _, certo = Veicoli.lista(C, 3, p)
        for i = l and #l or 0, 1, -1 do -- l'auto che Jason ha parcheggiato li' non conta
            if not del_gruppo(gruppo, (l :: any)[i].h) then
                table.remove(l :: any, i)
            end
        end
        if gruppo == DENTRO_TAXI and l then -- il posto e' vuoto di sicuro (tolto da noi, o il gioco non l'ha rimesso): si deposita col tasto, senza aspettare
            off.vuota = #l == 0 and certo and dc < LONTANO_DA or off.vuota and #l == 0 or nil
        end
        st.riposo = if l and #l == 0 and dc < LONTANO_DA then 3 else nil -- niente li': si riguarda tra qualche secondo, le ricerche servono anche ad altri
        if gruppo == DENTRO_TAXI and l and not (v[1] and v[1].presa) then
            st.riposo = math.max(st.riposo or 0, 2) -- le stesse ricerche servono ad assalto_baule.luau, per il taxi con la roba pagata
        end
        st.riprova = l == nil -- un altro modulo ha appena cercato: si riprova al prossimo quarto di secondo, se no potrebbe toccare sempre a lui
    else
        st.riprova = nil
        for _, e in v do
            molla(e)
        end
    end
    for i, q in PARCHEGGIATI do
        local d = lontano(px, py, q.x, q.y)
        local e = v[i] or { prove = 0 }
        if not l or d > LONTANO_A or d < NASCOSTI or e.fatto then
            continue
        end
        v[i] = e
        local h: string? = nil
        for _, a in l do
            local x, y = K.pos(a.h)
            h = h or (x and lontano(x, y, q.x, q.y) <= gruppo.accanto and a.h or nil)
        end
        if not h then
            if e.presa and not K.esiste(e.presa) then
                off.vuota = gruppo == DENTRO_TAXI or off.vuota -- il taxi dentro l'abbiamo tolto noi: si deposita col tasto, senza aspettare
            end
            molla(e) -- sparito, o spinto via da li'
            continue
        end
        local okt, tipo = n("ENTITY::GET_ENTITY_POPULATION_TYPE", "h->u32", h)
        local oki, inv = n(INVENTARIO, "h->i32", h)
        local oku, ultima = n("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
        local okv, corre = n("ENTITY::GET_ENTITY_SPEED", "h->f32", h)
        local no = if e.presa ~= h and (not okt or type(tipo) ~= "number" or tipo < 1 or tipo > 6 and tipo ~= 8) then "tipo " .. tostring(tipo)
            elseif not oki or inv ~= -1 and inv ~= 0 then "baule non vuoto, o non letto"
            elseif not oku or ultima == h or K.usata(h) or gruppo == DENTRO_TAXI and K.sua(h) then "e' un'auto di Jason, o non si sa"
            elseif gruppo == DENTRO_TAXI and K.carico() then "puo' avere dentro roba consegnata"
            elseif not okv or type(corre) ~= "number" or corre > 0.5 then "si muove"
            elseif not Veicoli.vuota(h) then "c'e' qualcuno dentro" else nil
        if no then
            molla(e)
            if e.no ~= no then
                e.no = no
                K.log(string.format("officina: %s %d resta: %s", gruppo.nome, i, no))
            end
        elseif d >= LONTANO_DA or gruppo == DENTRO_TAXI and d > 20 and not nella_officina(px, py) and serranda_giu() or K.visto(h, p) == false then
            e.prove += 1
            local _, dice = Veicoli.togli_auto(h)
            K.log(string.format("officina: %s %d, a %.0f m, prova %d: tipo %s, %s", gruppo.nome, i, d, e.prove, tostring(tipo), dice))
            e.presa = h
            if not K.esiste(h) then
                e.presa = nil
                off.vuota = gruppo == DENTRO_TAXI or off.vuota
            end
            if e.prove >= PROVE then
                e.fatto = true
                molla(e)
            end
            return -- uno al secondo
        else
            molla(e)
        end
    end
end
-- Chi sta dentro l'officina di giorno chiama la polizia (utente, 27/12): li' non ci deve essere nessuno. I dipendenti con cui si parla sono
-- seduti fuori e restano. Letti in gioco: tipo 4, gente comune messa dal gioco. Chiedere al gioco di sgomberare
-- attorno a loro non li toglie (27/12, otto prove). L'utente ha detto si' a toglierli davvero (28/12): si prendono e si cancellano, solo tipo 4 e quel
-- modello, e solo quando Jason non li puo' vedere. MAI il tipo 8: prenderne uno ha chiuso il gioco a Kerosene.
local FUORI_DA, PROVE_G, PROVE_T = 60, 3, 40 -- metri da Jason entro cui l'elenco li vede; prove a testa e per arrivo
local LAVORANTE = "0x8B334A8E4B5B476B" -- vise-validate: model-hash. Lo stesso di chi e' seduto fuori: per questo conta quanto si e' dentro
local function ben_dentro(x: number, y: number): boolean -- almeno un metro e mezzo oltre la facciata: chi sta fuori, anche contro il muro, non c'entra
    local dx, dy = x - SERRANDA.x, y - SERRANDA.y
    local fuori = -math.sin(SERRANDA.dir) * dx + math.cos(SERRANDA.dir) * dy
    return fuori < -1.5 and fuori > -PROFONDA - 2 and math.abs(math.cos(SERRANDA.dir) * dx + math.sin(SERRANDA.dir) * dy) < LARGA
end
local function lascia_presi() -- presi e rimasti li': tornano del gioco
    for h in off.presi or {} do
        if K.esiste(h) then
            n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, false, true)
            n("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(h))
        end
    end
    off.presi = nil
end
local function cancella(h: string): string
    local ok = Nativi.severa("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
    if not ok or not si("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", h) then
        return "non si prende"
    end
    off.presi = off.presi or {}
    off.presi[h] = true
    ok = Nativi.severa("ENTITY::DELETE_ENTITY", "buf->", buffer.fromstring(h)) -- la via di Homestead: nel suo log cosi' spariscono le persone di una casa
    return if ok then "ok" else "RIFIUTATO"
end
local function sgombera(p: string, px: number, py: number, lista: { string })
    local chiusa = not nella_officina(px, py) and serranda_giu()
    off.mandati = off.mandati or {}
    for _, h in lista do
        local x, y = K.pos(h)
        if h == p or not x or not ben_dentro(x, y) or (off.mandati[h] or 0) >= PROVE_G or (off.sgomberi or 0) >= PROVE_T then
            continue
        end
        local d = lontano(px, py, x, y)
        -- dalla strada, con la serranda giu', non li si vede; se no devono essere fuori dallo schermo
        if d > FUORI_DA or d < 4 or not (chiusa and d > 20) and K.visto(h, p) ~= false then
            continue
        end
        local okt, tipo = n("ENTITY::GET_ENTITY_POPULATION_TYPE", "h->u32", h)
        if not okt or type(tipo) ~= "number" or tipo ~= 4 and not (off.presi and off.presi[h]) or K.morto(h) or K.nostro(h) or K.gang(h)
            or si("PED::_IS_PED_A_COP", "h->b", h) or not si("PED::IS_PED_HUMAN", "h->b", h) or si("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", h, false, false, false) then
            continue
        end
        local okm, m = n("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        if not okm or string.upper(tostring(m)) ~= string.upper(LAVORANTE) then
            continue
        end
        local solo = true -- nessun altro in quel metro
        for _, altro in lista do
            local ax, ay = K.pos(altro)
            solo = solo and (altro == h or not ax or lontano(ax, ay, x, y) > 2)
        end
        if not solo then
            continue
        end
        local chi_e = descrivi(p, h) -- prima: dopo potrebbe non esserci piu'
        off.mandati[h], off.sgomberi = (off.mandati[h] or 0) + 1, (off.sgomberi or 0) + 1
        K.log(string.format("officina: tolgo chi e' dentro, %s tipo %d a %.1f, %.1f, %.0f m da Jason, prova %d", chi_e, tipo, x, y, d, off.mandati[h]))
        local fatto = cancella(h)
        K.log(string.format("officina: fatto: %s%s", fatto, if K.esiste(h) then ", c'e' ancora" else ", sparito"))
        return -- uno al secondo
    end
end
-- una volta al secondo
local function officina_passo(p: string, px: number, py: number, missione: boolean)
    if not K.taxi() then
        cancello(false)
        molla_tutti()
        lascia_presi()
        off.arrivato, off.prove, off.vuota = nil, nil, nil
        return
    end
    local d = lontano(px, py, CANCELLO.x, CANCELLO.y)
    if d > MOSTRA or (missione and d > CHIUDI) then
        cancello(false) -- tornando si richiede: il gioco puo' averlo ricaricato
    elseif d < NASCONDI and not missione and K.calmo() then -- mai mentre il mondo si carica
        cancello(true)
    end
    if d > MOSTRA then -- il prossimo e' un altro arrivo: si riconta da capo
        molla_tutti()
        lascia_presi()
        off[FUORI_TAXI.nome], off[DENTRO_TAXI.nome], off.vuota = nil, nil, nil
        off.arrivato, off.prove, off.mandati, off.sgomberi, off.gia = nil, nil, nil, nil, true
        return
    end
    serranda(p, px, py, lontano(px, py, SERRANDA.x, SERRANDA.y), missione)
    if missione then
        molla_tutti()
        lascia_presi()
    else
        if K.calmo() and K.libero() then
            parcheggiati(FUORI_TAXI, p, px, py)
        else
            molla_tutti()
        end
        if K.calmo() and K.libero() and d < FUORI_DA + 30 then
            sgombera(p, px, py, K.vicini(p))
        end
    end
end

-- il taxi dentro l'abbiamo tolto noi, in questo arrivo
function M.vuota(): boolean
    return off.vuota == true
end

---------------------------------------------------------------- giro

local sec, quarto = 0, 0
-- calma: nessuna lotta in corso a un covo, nessuna missione della storia (missione: c'e' una missione)
function M.passo(p: string, px: number, py: number, dt: number, calma: boolean, missione: boolean)
    if giro then
        giro_passo(p)
    end
    sec += dt
    if sec < 0.25 then
        return
    end
    sec = 0
    quarto = (quarto + 1) % 4 -- porte e lettura dei vicini una volta al secondo, in momenti diversi
    if quarto == 2 then
        porte_passo(px, py, missione)
    end
    vicini_passo(p, px, py, calma, quarto == 0)
    if quarto == 1 then
        officina_passo(p, px, py, missione)
    elseif not missione and K.taxi() and K.calmo() and K.libero() then
        local f, i = off[FUORI_TAXI.nome], off[DENTRO_TAXI.nome]
        if quarto == 3 or i and i.riprova and quarto == 0 then -- in un altro momento: le ricerche sono una alla volta
            parcheggiati(DENTRO_TAXI, p, px, py)
        elseif f and f.riprova then
            parcheggiati(FUORI_TAXI, p, px, py)
        end
    end
end

-- caricata un'altra partita: richieste e persone di prima non esistono piu'
function M.scorda()
    molla_tutti()
    lascia_presi()
    cancello(false)
    giro, off = nil, {}
    for _, t in K.D.porte do
        rendi(t.id) -- se la richiesta e' sopravvissuta al caricamento, non resta in giro
    end
    chieste = {}
    if chi then
        esci_di_casa()
    end
end

function M.via()
    giro = nil
    molla_tutti()
    lascia_presi()
    cancello(false)
    for _, t in K.D.porte do
        rendi(t.id)
    end
    if chi then
        esci_di_casa()
    end
end

return M
