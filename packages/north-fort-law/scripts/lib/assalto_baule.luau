-- La consegna nel baule del taxi in officina. Il borsone si mette nel baule con il gesto del gioco:
-- qui si guarda e basta quanto cala la tracolla mentre quel baule e' aperto, e si segna la paga. Se lo riprendi, la paga scende.
-- Tutto si conta appena la borsa sta ferma un secondo, non alla chiusura: morte, crash o cambio di personaggio non lasciano roba in sospeso.
-- Quello che sta nel baule e' in D.baule (pezzi non ancora ritirati), D.opv (valore) e D.cons = { pct, tetto, dato, chiusa, chi }:
-- dato = quanto di D.da_pagare viene da questi pezzi; chiusa = l'operazione e' conclusa, si puo' solo riprendere o rimettere.
-- La paga onesta viene prima di tutto: scende solo se si e' visto da dove viene la roba. Nel dubbio si paga, anche due volte:
--   il taxi con la roba si segue dovunque sia (carichi), anche guidato dal giocatore. Chiuso e vuoto = tutto ripreso, ma solo se quello
--   stesso taxi, chiuso e carico, si era gia' letto pieno: nessuno ha ancora provato che un baule chiuso si legga;
--   D.dubbi = contati quando nel baule c'era gia' altro: potevano essere rimasti a terra. Raccolti li' vicino, senza un'auto sua accanto,
--   la paga scende;
--   D.ripresi = usciti dal conto: a operazione conclusa si rimettono solo quelli.
-- D.vecchi = roba gia' ritirata, o di un'altra operazione, che puo' stare ancora nel baule: serve ad assalto_ritiro anche dopo un riavvio del gioco.
--   nil = partita di prima, non si sa: vale quello che si legge nel taxi al suo posto, se e' tutta refurtiva
-- K = log, D, T, soldi, avviso(testo), valori, tetto, pct(), op(), segna() (salva operazione e dati), inventario(p), quantita(inv, item),
-- mano(p) (il borsone in mano, o nil), ritiro() (la consegna a mano sta togliendo pezzi), chi(p), jason(p), morto(p), pos, esiste,
-- pagati(cosa, ripresi) (la roba lasciata indietro scende con la paga), consegna(vale, seconda, muto) (i due messaggi), aspetta(secondi), calma() (dieci secondi da un caricamento o da un salto), prova() (prima consegna dell'introduzione), base (letture di assalto_incontro, o nil)
local M: any = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'
local Veicoli = require("@/assalto_veicoli")
local K: any = nil

M.PUNTO = { x = -2372.6, y = 483.4, z = 3.0 } -- dietro il baule: calcolato, da vedere in gioco
M.DEPOSITO = { x = -2372.69, y = 490.52, z = 2.35 } -- dietro il baule dell'Impaler (assalto_rottame.luau), col tasto
local TAXI = { x = -2374.21, y = 486.15 }
-- il taxi cambia ogni volta: Stanier G2 (visto) e minivan (i due modelli che il gioco usa come taxi, dai dati di Kerosene)
local MODELLI = { ["0xBF0A70C52349C98F"] = true, ["0xAFB9906D03F76A66"] = true }
local PORTA, INVENTARIO = "0x098A5D55219FEBD4", "0xE4281958371DFEEC" -- GET_VEHICLE_DOOR_ANGLE_RATIO, inventario di un veicolo (-1 = vuoto)
local BAULE = 5
local INTORNO, DIETRO = 12, 6 -- metri dal punto: si guarda la borsa; il baule conta
local FERMA = 1 -- secondi senza cambiamenti prima di contare
local MANCA = 10 -- secondi senza vedere il taxi, stando a meno di 8 m: prompt di ripiego
local GESTO, TOGLI = "0xEDD6EAB0ADB4ABC9", "0xE9500D321E10C3ED" -- TASK_START_SCENARIO_IN_PLACE_HASH, CLEAR_PED_TASKS
local TELEFONO, GESTO_S, MESSAGGIO_S = 0xA98783F1, 6.5, 4

local tempo = 0
local S: any = {} -- quello che si vede adesso: ped, chi, q, h, quieto, taxi...
local borse: { [string]: any } = {} -- [borsone in mano] = { cosa = pezzi mai pagati, o nil se non si sa, dentro, dal_baule, gia }
local sparsi: { [number]: number } = {} -- messi giu' o nel baule senza che si potessero contare: ripresi, tornano nuovi
local posati: { [number]: number } = {} -- messi a terra a baule chiuso o vuoto: ripresi, non sono quelli contati
local carichi: { [string]: any } = {} -- [taxi] = { lotti = { { [oggetto] = quanti } }, vecchi = lotti gia' ritirati,
-- pieno_chiuso = chiuso e carico si e' letto pieno, stabile = secondi, tolti = lotti creduti ripresi,
-- da_dire = consegnato, il contenuto del borsone non e' ancora nel log }
local VUOTO_S = 10 -- secondi di "vuoto" di fila prima di crederci
local sue: { [string]: boolean } = {} -- auto usate dal giocatore: la roba puo' venire da li'
local miei: { [number]: number } = {} -- gia' pagati o suoi, messi nel baule
local tolti: { [number]: number } = {} -- gia' ritirati e ripresi dal baule: rimessi, tornano in D.vecchi
local ripreso = false -- i taxi carichi lasciati dallo script di prima sono stati riletti
local MEMORIA = "assalto_taxi" -- solo tra uno script e il suo ricaricamento
local SUA = 10 -- secondi: roba presa dal baule della propria auto, non da terra
local ignoti = 0 -- borsoni mai letti finiti nel baule
local senza_conto = 0 -- di quelli, in questa operazione, quanti non si sono contati neanche dopo l'attesa (solo per M.resta)
local ASPETTA_CONTO = 3 -- in gioco la tracolla cala un secondo dopo che il borsone e' sparito dalla mano (25/12)
local da_dire: number? = nil -- secondi prima di dire che un borsone non si e' potuto contare
local prima = false -- una consegna di cui Jason deve ancora scrivere
local scritta: any = nil -- quella: { vale = la parte di Jason, o nil; cons, da = il conto e quanto faceva prima; seconda = l'operazione era gia' consegnata }
local gesto: any = nil -- { p, t, vita, via, detto }

function M.inizia(k: any)
    K = k
end
local function scrivi(t: string)
    K.log("baule: " .. t)
end
-- vise.log non scrive l'ora: ora di gioco e secondi dal caricamento
local function ora(): string
    local _, h = Nativi.prova("CLOCK::GET_CLOCK_HOURS", "->i32")
    local _, m = Nativi.prova("CLOCK::GET_CLOCK_MINUTES", "->i32")
    return string.format("[%s:%s, %.1f s] ", tostring(h), if type(m) == "number" then string.format("%02d", m) else "?", tempo)
end
local function lontano(x: number, y: number, q: any): number
    return math.sqrt((x - q.x) ^ 2 + (y - q.y) ^ 2)
end
local function numero(nome: string, firma: string, ...): number?
    local ok, n = Nativi.prova(nome, firma, ...)
    return if ok and type(n) == "number" and n == n then n else nil
end
local function elenco(t: any): string
    local l = {}
    for item, n in t do
        table.insert(l, string.format("%08X x%d", item, n))
    end
    return if #l > 0 then table.concat(l, ", ") else "niente"
end
local function borsa(p: string): { [number]: number }?
    local inv = K.inventario(p)
    if not inv then
        return nil
    end
    local t = {}
    for item in K.valori do
        local q = K.quantita(inv, item)
        if q == nil then
            return nil
        end
        t[item] = q
    end
    return t
end
local function gia_pagati(item: number): number
    return K.D.pagato[tostring(item)] or 0
end
local function pronta(): any
    local o = K.op()
    return if o and (o.fase == "pulito" or o.fase == "rientro") then o else nil
end

---------------------------------------------------------------- il conto

-- da_pagare cambia solo della differenza
local function ricalcola(o: any, perche: string)
    local D = K.D
    local c = D.cons
    local mia = o ~= nil and not c.chiusa
    if mia then -- quello che l'operazione ha gia' preso con altre consegne
        c.tetto = math.max(0, K.tetto - ((o.pagata or 0) - c.dato))
    end
    D.opv = 0
    for k, n in D.baule do
        D.opv += n * (K.valori[tonumber(k)] or 0)
    end
    local nuovo = math.min(math.floor(D.opv * c.pct / 100), c.tetto)
    if mia then
        o.pagata = (o.pagata or 0) + nuovo - c.dato
    end
    D.da_pagare = math.max(0, D.da_pagare + nuovo - c.dato)
    if nuovo ~= c.dato then
        scrivi(ora() .. string.format("paga %s: %d -> %d, %s", if nuovo < c.dato then "SCENDE" else "sale", c.dato, nuovo, perche))
    end
    c.dato = nuovo
end
-- consegnato con i prezzi di una versione vecchia e non ancora ritirato: vale quello di adesso
local prezzata: any = nil
local function prezzi()
    local D = K.D
    if D.cons == prezzata then
        return
    end
    if D.cons and D.op and not K.op() then -- l'operazione salvata non e' ancora ripresa: il suo conto cambia insieme alla paga
        return
    end
    prezzata = D.cons
    if not D.cons then
        return
    end
    local tot = 0
    for k, n in D.baule do
        tot += n * (K.valori[tonumber(k)] or 0)
    end
    if tot ~= D.opv then
        local prima_dato = D.cons.dato
        ricalcola(pronta(), "prezzi aggiornati")
        if D.cons.chiusa and D.cred and D.cred.chi == D.cons.chi then -- operazione chiusa: il suo massimo si conta li'
            D.cred.pagata = (D.cred.pagata or 0) + D.cons.dato - prima_dato
        end
        K.segna()
    end
end
-- i lotti di prima non sono piu' nel conto: ritirati, o di un'altra operazione
local function archivia()
    for _, c in carichi do
        for _, l in c.lotti do
            table.insert(c.vecchi, l)
        end
        c.lotti, c.tolti = {}, nil
    end
end
local function sparge(cosa: { [number]: number })
    for item, n in cosa do
        sparsi[item] = (sparsi[item] or 0) + n
    end
end
local function piu(t: any, k: any, n: number) -- n puo' essere negativo; zero non resta
    local v = math.max(0, (t[k] or 0) + n)
    t[k] = if v > 0 then v else nil
end
-- il conto si azzera: quello che era nel baule e' roba gia' pagata, o di un'altra operazione
local function invecchia()
    for k, n in if K.D.vecchi then K.D.baule else {} do
        piu(K.D.vecchi, k, n)
    end
    archivia()
end
-- pezzi mai pagati finiti nel baule. false: non si possono contare, e restano nuovi
local function entra(cosa: { [number]: number }, chi: string?): boolean
    if next(cosa) == nil then
        return false
    end
    if not S.al_posto then
        sparge(cosa)
        scrivi("non conta, il taxi e' altrove: " .. elenco(cosa))
        return false
    end
    local D, o, c = K.D, pronta(), K.D.cons
    if o then
        o.chi = o.chi or chi
        if chi == nil or o.chi ~= chi then
            K.avviso(K.T("altro_personaggio"))
            sparge(cosa)
            return false
        end
        if not c or c.chiusa then
            o.pct = o.pct or K.pct()
            c = { pct = o.pct, tetto = 0, dato = 0, chi = chi }
            invecchia()
            D.baule, D.cons, D.ripresi = {}, c, {}
        end
    elseif K.op() or not c or c.chi ~= chi then
        K.avviso(K.T("solo_operazioni"))
        sparge(cosa)
        return false
    else -- operazione conclusa: si rimette solo quello che era gia' nel conto
        local buoni, altri = {}, {}
        for item, n in cosa do
            local b = math.min(n, D.ripresi[tostring(item)] or 0)
            buoni[item] = if b > 0 then b else nil
            altri[item] = if n > b then n - b else nil
        end
        if next(altri) then
            sparge(altri)
            scrivi("fuori dall'operazione, non conta: " .. elenco(altri))
            K.avviso(K.T("solo_operazioni"))
        end
        if next(buoni) == nil then
            return false
        end
        cosa = buoni
    end
    local nuova = false -- non solo roba ripresa e rimessa
    for item, n in cosa do
        nuova = nuova or n > (D.ripresi[tostring(item)] or 0)
    end
    local dato = c.dato
    local certo = S.pieno == false -- il baule era vuoto e adesso no: e' entrata questa
    local di_prima = carichi[S.taxi] and #carichi[S.taxi].lotti > 0
    if certo and di_prima then -- vuoto, ma ci si era contata della roba: puo' essere quella, ripresa e rimessa. Lo dice verifica()
        certo = false
    elseif certo then -- un altro taxi: quella di prima non e' qui, e non si puo' piu' controllare
        D.dubbi = {}
    end
    for item, n in cosa do
        local k = tostring(item)
        D.baule[k] = (D.baule[k] or 0) + n
        piu(D.ripresi, k, -n)
        if not certo then
            piu(D.dubbi, k, n)
        end
    end
    S.pieno = true
    local carico = carichi[S.taxi] or { lotti = {}, vecchi = {} }
    carichi[S.taxi], carico.tolti = carico, nil
    table.insert(carico.lotti, table.clone(cosa))
    carico.da_dire = true
    ricalcola(o, "messi nel baule " .. elenco(cosa))
    K.pagati(cosa, false)
    if o and nuova and S.jason == true and scritta == nil then -- il messaggio e' di Jason
        prima, scritta = true, { cons = c, da = dato, seconda = o.consegnato == true }
    end
    if o and not o.consegnato then
        o.consegnato = true
        D.ops += 1
        K.riuscita()
    end
    S.cambiato = true
    if da_dire then -- era il borsone che si aspettava di contare: non e' piu' uno sconosciuto. Senza, ripreso e rimesso si contava due volte (27/12)
        ignoti = math.max(0, ignoti - 1)
    end
    da_dire = nil -- contato: niente avviso
    scrivi("dentro " .. elenco(cosa) .. ", paga " .. c.dato .. (if certo then "" else ", forse a terra"))
    return true
end
-- toglie quei pezzi dai lotti dei taxi: prima un lotto uguale, poi quello che c'e'. Torna quanti ce n'erano
local function scarica(cosa: { [number]: number }): { [number]: number }
    local c_erano, elenchi = {}, {}
    if S.taxi and carichi[S.taxi] then
        table.insert(elenchi, carichi[S.taxi].lotti)
        table.insert(elenchi, carichi[S.taxi].vecchi)
    end
    for h, c in carichi do
        if h ~= S.taxi then
            table.insert(elenchi, c.lotti)
            table.insert(elenchi, c.vecchi)
        end
    end
    for _, lotti in elenchi do
        for i, l in lotti do
            local uguale = true
            for item, n in cosa do
                uguale = uguale and l[item] == n
            end
            for item in l do
                uguale = uguale and cosa[item] ~= nil
            end
            if uguale then
                table.remove(lotti, i)
                return table.clone(cosa)
            end
        end
    end
    for item, n in cosa do
        local resta = n
        for _, lotti in elenchi do
            for _, l in lotti do
                local b = math.min(resta, l[item] or 0)
                piu(l, item, -b)
                resta -= b
            end
        end
        c_erano[item] = n - resta
    end
    for _, lotti in elenchi do
        for i = #lotti, 1, -1 do
            if next(lotti[i]) == nil then
                table.remove(lotti, i)
            end
        end
    end
    return c_erano
end
-- pezzi ripresi: prima quelli del conto, poi quelli mai contati. Torna quelli che erano gia' pagati, o tuoi
local function esce(cosa: { [number]: number }, perche: string): { [number]: number }
    local D, tuoi, tolto = K.D, {}, false
    local c_erano = scarica(cosa)
    for item, n in cosa do
        local k = tostring(item)
        local b = math.min(n, D.baule[k] or 0)
        if b > 0 then
            piu(D.baule, k, -b)
            piu(D.ripresi, k, b)
            K.pagati({ [item] = b }, true)
            tolto = true
        end
        local s = math.min(n - b, sparsi[item] or 0)
        piu(sparsi, item, -s)
        local resto = n - b - s
        local v = math.min(resto, if D.vecchi then D.vecchi[k] or 0 else 0)
        if v > 0 then
            piu(D.vecchi, k, -v)
            piu(tolti, item, v)
        end
        if ignoti > 0 then -- con un borsone mai letto li' dentro sono sicuri solo quelli contati
            resto = math.min(resto, math.max(0, (c_erano[item] or 0) - b))
        end
        if resto > 0 then
            tuoi[item] = resto
        end
    end
    if tolto and D.cons then
        ricalcola(pronta(), perche)
        S.cambiato = true
    end
    scrivi(ora() .. "fuori " .. elenco(cosa) .. (if D.cons then ", paga " .. D.cons.dato else ""))
    return tuoi
end
local function a_tracolla(tuoi: { [number]: number })
    for item, n in tuoi do
        K.D.pagato[tostring(item)] = gia_pagati(item) + n
    end
end
-- raccolti vicino al taxi a baule chiuso: prima quelli posati li', poi quelli contati che forse non erano mai entrati
local function da_terra(su: { [number]: number })
    local presi = {}
    for item, n in su do
        local a = math.min(n, posati[item] or 0)
        piu(posati, item, -a)
        local b = math.min(n - a, K.D.dubbi[tostring(item)] or 0)
        if b > 0 and (S.sua or math.huge) < SUA then
            scrivi(ora() .. "borsa salita vicino alla sua auto, puo' venire da li': la paga resta")
            return
        elseif b > 0 then
            presi[item] = b
            piu(K.D.dubbi, tostring(item), -b)
        end
    end
    if next(presi) then
        a_tracolla(esce(presi, "raccolti da terra vicino al taxi, erano contati"))
    end
end
local function coperti(cosa: any, da: any): boolean
    for item, n in cosa do
        if (da[item] or 0) < n then
            return false
        end
    end
    return true
end
local function meno_di(t: any, cosa: any)
    for item, n in cosa do
        piu(t, item, -n)
    end
end
-- la borsa e' salita a baule aperto: nel dubbio si sceglie quello che non toglie niente a nessuno
local function dal_taxi(tutti: { [number]: number })
    local su = {}
    for item, n in tutti do
        local a = math.min(n, posati[item] or 0)
        piu(posati, item, -a)
        piu(sparsi, item, -a)
        if n > a then
            su[item] = n - a
        end
    end
    if next(su) == nil then
        scrivi(ora() .. "ripresi quelli posati a terra")
    elseif coperti(su, sparsi) then -- prima del borsone mai letto: di questi si sa che cosa sono (visto in gioco il 24/12)
        meno_di(sparsi, su)
        scrivi(ora() .. "ripresa roba mai contata: " .. elenco(su))
    elseif ignoti > 0 then
        ignoti -= 1
        senza_conto = math.max(0, senza_conto - 1)
        scrivi(ora() .. "ripreso, forse, il borsone mai letto: la paga resta, " .. elenco(su))
    elseif coperti(su, miei) then
        meno_di(miei, su)
        a_tracolla(su)
        scrivi(ora() .. "ripresa roba sua o gia' pagata: " .. elenco(su))
    elseif (S.sua_aperta or math.huge) < SUA and S.dentro ~= false then
        scrivi(ora() .. "accanto c'e' il baule della sua auto, aperto o non letto: la paga resta, " .. elenco(su))
    else
        local tuoi = esce(su, "ripresi dal baule del taxi, aperto")
        meno_di(miei, tuoi)
        a_tracolla(tuoi)
    end
end
local function valore(l: any): number
    local tot = 0
    for item, n in l do
        tot += n * (K.valori[item] or 0)
    end
    return tot
end
-- un borsone preso dal baule del taxi finisce chissa' dove senza che si sia letto: nel dubbio era quello che vale meno
local function sparito(info: any)
    local meglio = nil
    if info.dal_baule and ignoti == 0 and next(sparsi) == nil and next(miei) == nil then
        for _, c in carichi do
            if #c.vecchi > 0 then -- forse era roba gia' ritirata
                meglio = nil
                break
            end
            for _, l in c.lotti do
                if not meglio or valore(l) < valore(meglio) then
                    meglio = l
                end
            end
        end
        meglio = meglio and table.clone(meglio)
    end
    info.dal_baule, info.dubbio, info.gia = nil, nil, {}
    if meglio and next(meglio) then
        esce(meglio, "un borsone preso dal baule del taxi e portato via")
        sparge(meglio) -- se nel baule e' rimasto proprio quello, ripreso torna nuovo
    else
        scrivi(ora() .. "un borsone portato via senza sapere quale: la paga resta")
    end
end

---------------------------------------------------------------- che cosa si e' mosso

-- il baule di quel taxi ha dentro qualcosa; nil = il taxi non risponde
local function pieno(): boolean?
    local id = if S.taxi and K.esiste(S.taxi) then numero(INVENTARIO, "h->i32", S.taxi) else nil
    return if id then id ~= -1 and id ~= 0 else nil
end
-- la borsa e le mani sono passate da S.q e S.h a q e h
local function conta(q: { [number]: number }, h: string?, aperto: boolean, dentro: boolean)
    local a, h0 = S.q, S.h
    local giu, su, nuovi = {}, {}, {} -- calati, saliti; e dei calati quelli mai pagati
    local scesi, saliti = false, false
    for item, prima_q in a do
        local ora = q[item]
        -- via la tracolla, su quella che avevi in mano, tutto in un attimo: vale il punto piu' basso
        local basso = if h0 and not h then math.min(S.basso[item], ora) else ora
        if h0 and h and h0 ~= h then -- i due borsoni scambiati di posto
            basso = 0
        end
        basso = math.min(basso, prima_q)
        if prima_q > basso then
            giu[item], scesi = prima_q - basso, true
            local n = math.max(0, prima_q - gia_pagati(item)) - math.max(0, basso - gia_pagati(item))
            if n > 0 then
                nuovi[item] = n
            end
        end
        if ora > basso then
            su[item], saliti = ora - basso, true
        end
    end
    S.q, S.h, S.basso = q, h, table.clone(q)
    local function abbassa() -- quelli gia' pagati o tuoi non sono piu' nella borsa
        for item in giu do
            local k = tostring(item)
            K.D.pagato[k] = math.min(gia_pagati(item), q[item])
        end
    end
    local info = if h0 then borse[h0] else nil
    if h0 and h ~= h0 then -- il borsone in mano non c'e' piu'
        info = info or {}
        if saliti then -- e' a tracolla
            if info.dal_baule then
                dal_taxi(su)
            elseif info.dubbio then
                da_terra(su)
            elseif info.gia then
                a_tracolla(info.gia)
            end
            borse[h0], su, saliti = nil, {}, false
        elseif not h and aperto and dentro then
            if info.cosa then
                info.dentro = entra(info.cosa, S.chi)
            elseif info.dal_baule then
                if S.pieno ~= false then -- c'era altro: forse e' rimasto a terra. Quale fosse non si sa
                    local l = carichi[S.taxi] and carichi[S.taxi].lotti[1]
                    for item, n in l or {} do
                        piu(K.D.dubbi, tostring(item), n)
                    end
                end
            else
                ignoti += 1
                scrivi(ora() .. "borsone non ancora letto nel baule: aspetto il conto")
                da_dire = ASPETTA_CONTO
            end
            borse[h0] = info
        else
            if not aperto and (info.dal_baule or info.dubbio) then
                sparito(info)
            end
            borse[h0] = info
        end
    end
    if h and h ~= h0 then -- in mano ce n'e' uno nuovo
        info = borse[h]
        if scesi then -- la tracolla: si conta quando finisce nel baule
            borse[h] = { cosa = nuovi, gia = {} }
            for item, n in giu do
                borse[h].gia[item] = n - (nuovi[item] or 0)
            end
            abbassa()
            scrivi("in mano " .. elenco(nuovi))
        elseif info then
            if info.dentro then
                info.gia, info.dentro = esce(info.cosa, "ripreso in mano un borsone contato"), false
                for item, n in info.cosa do
                    piu(K.D.dubbi, tostring(item), -n)
                end
            end
        elseif aperto then -- preso dal baule, o da quello della sua auto
            if (S.sua_aperta or math.huge) < SUA and S.dentro ~= false then
                scrivi(ora() .. "in mano, ma accanto c'e' il baule della sua auto: la paga resta")
            else
                borse[h] = { dal_baule = true }
            end
        elseif next(K.D.dubbi) and (S.sua or math.huge) >= SUA then -- raccolto da terra: forse uno gia' contato
            borse[h] = { dubbio = true }
        end
    elseif scesi then
        if aperto and dentro then
            entra(nuovi, S.chi)
            for item, n in giu do
                local gia = n - (nuovi[item] or 0)
                piu(miei, item, gia)
                local v = if S.al_posto then math.min(gia, tolti[item] or 0) else 0
                if v > 0 and K.D.vecchi then
                    piu(tolti, item, -v)
                    piu(K.D.vecchi, tostring(item), v)
                end
            end
            abbassa()
        elseif aperto then -- a terra davanti al baule: non conta
            scrivi(ora() .. "a terra (il baule si legge vuoto), non conta: " .. elenco(nuovi))
            sparge(nuovi)
            for item, n in giu do
                piu(posati, item, n)
            end
        elseif S.vicino then
            for item, n in giu do
                piu(posati, item, n)
            end
        end
    end
    if saliti then
        if aperto then
            dal_taxi(su)
        elseif S.vicino then
            da_terra(su)
        end
    end
    K.segna()
end
local function uguali(a: any, b: any): boolean
    for k, n in a do
        if b[k] ~= n then
            return false
        end
    end
    return true
end
local function via_guardia()
    S.q, S.h, S.basso, S.visto, S.attesa, S.annotato, S.aperto = nil, nil, nil, nil, nil, nil, false
end
-- quello che si e' mosso nell'ultimo secondo e non e' ancora nel conto: vale l'ultima lettura buona
local function chiudi()
    local v = S.visto
    if S.q and v and S.attesa and (not uguali(S.q, v.q) or S.h ~= v.h) then
        conta(v.q, v.h, S.aperto, S.dentro == true)
    end
    S.attesa = nil
end
local function trova(p: string): string?
    if not K.base then
        return nil
    end
    local suo = nil -- l'ultima auto del giocatore non e' mai il taxi dell'officina
    local ok, ultima = Nativi.prova("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
    if ok then
        suo = ultima
    end
    local chi, meno = nil, 4
    for _, h in K.base.vicini(p, "auto") or {} do
        if (h ~= suo or carichi[h]) and MODELLI[K.base.modello(h)] then
            local d = K.base.lontano_da(h, TAXI.x, TAXI.y)
            if d <= meno then
                chi, meno = h, d
            end
        end
    end
    return chi
end

-- Di chi e' l'auto ferma al posto del taxi. Dopo un riavvio del gioco non si sa piu' quali ha guidato lui: D.posto lo ricorda nella partita.
-- "ok" = del gioco: il posto si e' visto vuoto, o l'auto che c'era e' stata cambiata. "suo:" non si toglie mai; "x:" = non si e' visto
local posto_t, vuoti = 0, 0
local vuoto_n, prove = 0, 0 -- letture di fila del baule vuoto; prove di leggere quello di una partita di prima
-- tutta la refurtiva, tanti quanti sono
local function tutta(): { [number]: number }
    local t = {}
    for item in K.valori do
        t[item] = 999
    end
    return t
end
local L: any = { t = 0, prove = 0 } -- la ricerca da lontano: secondi, detto, prove
-- il taxi al suo posto ha nel baule roba gia' pagata e lo script non lo sa: il gioco e' stato riavviato, o la partita e' di prima
local function ritrova(h: string, da: number?) -- da = metri da Jason, se e' lontano: li' un vuoto puo' essere un baule non ancora caricato
    local D, c = K.D, carichi[h]
    if next(D.baule) or c and (#c.lotti > 0 or next(c.vecchi)) then
        return
    end
    local id = numero(INVENTARIO, "h->i32", h)
    if da and L.detto ~= tostring(id) then
        L.detto = tostring(id)
        scrivi(string.format("taxi dell'officina trovato da lontano, a %.0f m: inventario %s", da, tostring(id)))
    end
    if id == nil or da and (id == -1 or id == 0) then
        return
    elseif id == -1 or id == 0 then
        vuoto_n += 1
        if vuoto_n >= 3 and (D.vecchi == nil or next(D.vecchi)) then
            D.vecchi = {}
            K.segna()
        end
        return
    end
    vuoto_n = 0
    if D.vecchi == nil then
        if D.ops == 0 or (if da then L.prove else prove) >= 3 or not K.via_taxi or ignoti > 0 or next(sparsi) or S.aperto then
            return
        end
        if numero("ENTITY::GET_ENTITY_POPULATION_TYPE", "h->u32", h) == 8 then -- puo' essere un'auto sua con roba sua: non si indovina
            if not L.otto then
                L.otto = true
                scrivi("nel taxi c'e' qualcosa, ma non si sa se e' roba gia' pagata (popolazione 8): resta")
            end
            return
        end
        if da then
            L.prove += 1
        else
            prove += 1
        end
        local si, dice, tot = K.via_taxi.solo_nostri(K, id, tutta())
        if not si then
            if (if da then L.prove else prove) >= 3 then
                scrivi("nel taxi c'e' qualcosa e non so se e' tutta roba pagata: " .. dice)
            end
            return
        end
        D.vecchi = {}
        for item, n in tot do
            D.vecchi[tostring(item)] = if n > 0 then n else nil
        end
        K.segna()
    end
    local l = {}
    for k, n in D.vecchi do
        l[tonumber(k) :: number] = n
    end
    if next(l) then
        carichi[h] = { lotti = {}, vecchi = { l } }
        scrivi("ritrovato il taxi con la roba gia' pagata, al massimo " .. elenco(l))
    end
end
-- La roba pagata da ritirare e' D.vecchi, che si salva con la busta (nil = partita di prima, da leggere). Jason torna da lontano: il taxi
-- si cerca attorno al suo posto appena esiste, senza che ci sia mai passato; poi lo toglie assalto_ritiro
local function da_lontano(p: string, px: number, py: number, t: number)
    local d = lontano(px, py, TAXI)
    if d > 160 then
        L = { t = 0, prove = 0 }
        return
    end
    L.t += t
    if L.t < 0.5 or not K.via_taxi or not K.base or not K.calma() then -- niente elenchi mentre il mondo si carica
        return
    end
    L.t = 0
    local D = K.D
    if if D.vecchi then next(D.vecchi) == nil else D.ops == 0 then
        return
    end
    for h, c in carichi do
        if next(c.vecchi) and K.esiste(h) then
            return
        end
    end
    local l = Veicoli.lista({ tipo = "auto", x = TAXI.x, y = TAXI.y, z = M.PUNTO.z }, 4, p)
    for _, a in l or {} do
        if MODELLI[K.base.modello(a.h)] then
            ritrova(a.h, d)
            return
        end
    end
end
-- Jason lo ha sullo schermo? nil = non si sa. La proiezione di un punto e' quella che Kerosene usa in gioco (game.cpp, worldToScreen):
-- un "no" vale solo dopo che ha risposto "si'" almeno una volta, e si prova con Jason stesso. IS_ENTITY_ON_SCREEN in piu', per prudenza
local schermo = false
local bx, by = buffer.create(16), buffer.create(16)
local function sullo_schermo(x: number, y: number, z: number): boolean?
    local ok, si = Nativi.prova("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", x, y, z, bx, by)
    if not ok or type(si) ~= "boolean" then
        return nil
    end
    local a, b = buffer.readf32(bx, 0), buffer.readf32(by, 0)
    return si and a > -0.05 and a < 1.05 and b > -0.05 and b < 1.05
end
local function visto(h: string, p: string): boolean?
    local x, y, z = K.base.pos(h)
    if not schermo then
        local jx, jy, jz = K.base.pos(p)
        schermo = jx ~= nil and sullo_schermo(jx, jy, jz) == true
    end
    local su = K.base.chiedi("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", h)
    if not x or not schermo or su == nil then
        return nil
    elseif su then
        return true
    end
    for _, q in { { 0, 0 }, { 2.6, 0 }, { -2.6, 0 }, { 0, 2.6 }, { 0, -2.6 } } do -- il centro e gli angoli dell'auto
        local si = sullo_schermo(x + q[1], y + q[2], z + 0.5)
        if si ~= false then
            return si
        end
    end
    return false
end
M.visto = visto
-- nel taxi dell'officina puo' esserci roba consegnata: lo toglie assalto_ritiro, dopo mezzanotte. Da lontano un baule pieno puo' leggersi vuoto
function M.carico(): boolean
    local D = K.D
    return if D.vecchi then next(D.vecchi) ~= nil or (D.cons ~= nil and next(D.baule) ~= nil) else D.ops > 0
end
function M.sua(h: string): boolean -- li' ci ha lasciato la sua auto, e da allora non e' cambiata
    return K.base == nil or K.D.posto == "suo:" .. tostring(K.base.modello(h))
end
function M.usata(h: string): boolean -- guidata da Jason qui attorno, o con dentro roba contata
    return sue[h] == true or carichi[h] ~= nil
end
local function posto_passo(p: string, t: number)
    posto_t += t
    if posto_t < 1 or not K.base then
        return
    end
    posto_t = 0
    local vicine = K.base.vicini(p, "auto")
    if not vicine then
        return
    end
    local h, meno = nil, 4
    for _, a in vicine do
        local d = if MODELLI[K.base.modello(a)] then K.base.lontano_da(a, TAXI.x, TAXI.y) else math.huge
        if d <= meno then
            h, meno = a, d
        end
    end
    local ora_e = K.D.posto
    if not h then
        vuoti += 1
        ora_e = if vuoti >= 3 then "ok" else ora_e
    else
        vuoti = 0
        local m = K.base.modello(h)
        local prima_m = string.match(ora_e or "", ":(.+)$")
        if sue[h] then
            ora_e = "suo:" .. m
        elseif not S.letta_sua then
            ora_e = if ora_e == "suo:" .. m then ora_e else "x:" .. m
        elseif ora_e ~= "ok" then
            ora_e = if prima_m and prima_m ~= m then "ok" else ora_e or "x:" .. m
        end
    end
    if ora_e ~= K.D.posto then
        K.D.posto = ora_e
        scrivi("posto del taxi: " .. tostring(ora_e))
        K.segna()
    end
    if h then
        ritrova(h)
    end
end

-- il taxi da guardare: quello con la roba vicino al giocatore, meglio se col baule aperto; se no quello al suo posto
local function scegli(p: string, px: number, py: number, d: number): string?
    local scelto, meno = nil, INTORNO
    local function prova(h: string)
        local l = K.base.lontano_da(h, px, py)
        local r = if l <= INTORNO then numero(PORTA, "h,i32->f32", h, BAULE) else nil
        l -= if r and r > 0.2 then 100 else 0
        if l <= meno then
            scelto, meno = h, l
        end
    end
    for h, c in carichi do
        if K.esiste(h) then
            prova(h)
        elseif not c.colpi then -- (se lo toglie assalto_ritiro, lo chiude lui) il gioco l'ha tolto, con quello che c'era dentro: la paga resta
            if #c.lotti > 0 then
                K.D.dubbi = {} -- quello che c'era non si puo' piu' controllare
            end
            carichi[h] = nil
        end
    end
    local al_posto = if d <= INTORNO then trova(p) else nil
    if al_posto then
        prova(al_posto)
    end
    if not scelto and K.D.cons and K.base and d > INTORNO then -- tenuto in garage torna con un altro riferimento
        for _, h in K.base.vicini(p, "auto") or {} do
            local r = if MODELLI[K.base.modello(h)] and K.base.lontano_da(h, px, py) <= 8 then numero(PORTA, "h,i32->f32", h, BAULE) else nil
            if r and r > 0.05 then
                prova(h)
            end
        end
    end
    return scelto
end
local function somma(lotti: any): { [number]: number }
    local t = {}
    for _, l in lotti do
        for item, n in l do
            t[item] = (t[item] or 0) + n
        end
    end
    return t
end
-- come si legge il baule, a ogni cambiamento e a ogni ritorno: serve a sapere come risponde da chiuso
local function annota()
    if not S.taxi or not K.esiste(S.taxi) then
        return
    end
    local c = carichi[S.taxi]
    local contati = if c then elenco(somma(c.lotti)) else "niente"
    local id = numero(INVENTARIO, "h->i32", S.taxi)
    local porta = numero(PORTA, "h,i32->f32", S.taxi, BAULE)
    local come = string.format("%s, contati dentro: %s, ritirati: %s -> %s", if porta == nil then "porta non letta" elseif porta > 0.05 then "APERTO" else "CHIUSO",
        contati, if c then elenco(somma(c.vecchi)) else "niente", if id == nil then "NON LETTO" elseif id == -1 or id == 0 then "VUOTO" else "PIENO")
    if come ~= S.annotato then
        S.annotato = come
        scrivi(ora() .. string.format("lettura taxi %s: %s (inventario %s)", K.base.modello(S.taxi), come, tostring(id)))
    end
end
-- a baule chiuso: dei pezzi contati nel dubbio (forse rimasti a terra, forse un borsone ripreso e rimesso) valgono quelli che ci sono davvero.
-- Solo se il baule si legge tutto, non e' vuoto, e la roba contata non puo' stare in un altro taxi
local V: any = {} -- { chiave, t, prove }
local function verifica(t: number)
    local D = K.D
    if not D.cons or next(D.dubbi) == nil or not S.taxi or not S.al_posto or S.aperto or S.attesa or S.h or da_dire or not K.via_taxi or (D.op and not K.op()) then
        V = {}
        return
    end
    local chiave = S.taxi .. elenco(D.dubbi) .. elenco(D.baule)
    if chiave ~= V.chiave then
        V = { chiave = chiave, t = 0, prove = 0 }
    end
    V.t += t
    if V.t < (if V.letto then 1 else 2) or V.prove >= 4 then
        return
    end
    V.t = 0
    V.prove += 1
    for h, c in carichi do
        if h ~= S.taxi and #c.lotti > 0 then
            return
        end
    end
    local id = numero(INVENTARIO, "h->i32", S.taxi)
    if id == nil or id == -1 or id == 0 then
        return
    end
    local contati = {}
    for k, q in D.baule do
        contati[tonumber(k) :: number] = q
    end
    local veri = K.via_taxi.quanti(K, id, contati)
    if not veri or next(veri) == nil then
        return
    end
    local letto = elenco(veri)
    if V.letto ~= letto then -- due letture uguali di fila
        V.letto = letto
        return
    end
    V.prove = 4
    -- quello che si e' visto entrare in questo taxi; dopo un riavvio non si sa, e vale tutto il conto
    local carico = carichi[S.taxi]
    local qui: any = if carico and #carico.lotti > 0 then somma(carico.lotti) else contati
    local troppi = {}
    for k, d in D.dubbi do
        local item = tonumber(k) :: number
        local n = math.min(d, D.baule[k] or 0, (qui[item] or 0) - (veri[item] or 0))
        if n > 0 then
            troppi[item] = n
        end
    end
    if next(troppi) then
        scrivi(ora() .. "contati " .. elenco(contati) .. ", nel baule ci sono " .. elenco(veri))
        for item, n in troppi do
            piu(D.dubbi, tostring(item), -n)
        end
        local cambiato, c = S.cambiato, D.cons
        esce(troppi, "contati due volte, o rimasti fuori dal baule")
        S.cambiato, S.paga = cambiato, c.dato -- non ha ripreso niente lui: si dice solo il conto giusto
        if not cambiato then
            K.avviso(K.T("depositata", K.soldi(D.opv), c.pct, K.soldi(c.dato)))
        end
        K.segna()
    end
end
-- il giocatore e' tornato al taxi, chiuso: se la roba contata non c'e' piu', l'ha ripresa lui
local function riconta(t: number)
    local c = if S.taxi then carichi[S.taxi] else nil
    local dentro = if c and not S.aperto and not S.attesa then pieno() else nil
    if not c or dentro == nil then
        return
    end
    if dentro ~= c.ultimo then
        c.ultimo, c.stabile = dentro, 0
    end
    c.stabile += t
    if dentro and c.stabile >= FERMA and #c.lotti > 0 and not c.pieno_chiuso then
        c.pieno_chiuso = true
        scrivi(ora() .. "chiuso e carico si legge PIENO: da adesso ci si puo' fidare di un vuoto")
    end
    if dentro and c.stabile >= FERMA and #c.lotti > 0 and c.da_dire and K.via_taxi and S.taxi then
        c.da_dire = nil
        local id = numero(INVENTARIO, "h->i32", S.taxi)
        scrivi("borsone alla consegna: " .. (if id then K.via_taxi.contenuto(K, id, somma(c.lotti)) else "inventario non letto"))
    end
    if dentro == (c.tolti == nil) or c.stabile < (if dentro then 3 else VUOTO_S) then
        return
    elseif not dentro and (not c.pieno_chiuso or not K.D.cons) then
        if #c.lotti > 0 and not c.detto then
            c.detto = true
            scrivi(ora() .. "chiuso si legge VUOTO, ma questo taxi non si e' mai letto pieno da chiuso: non tocco la paga")
        end
        return
    end
    if dentro then -- letto vuoto per sbaglio: rimesso com'era
        if K.D.cons then
            for item, n in somma(c.tolti) do
                piu(K.D.baule, tostring(item), n)
                piu(K.D.ripresi, tostring(item), -n)
            end
            c.lotti = c.tolti
            ricalcola(pronta(), "il baule non era vuoto")
            S.cambiato = true
        end
        c.tolti = nil
    else
        local via = somma(c.lotti)
        if next(via) == nil then -- resta in elenco: e' il taxi dell'officina anche se il giocatore l'ha guidato
            return
        end
        c.tolti = { via }
        esce(via, "taxi chiuso, prima pieno e adesso vuoto da " .. VUOTO_S .. " s")
        c.lotti = {}
        local info = if S.h then borse[S.h] else nil
        if info and info.dal_baule then -- ce l'ha ancora in mano: si sa che cos'e'
            info.dal_baule, info.cosa, info.gia = nil, via, {}
        end
    end
    K.segna()
end

---------------------------------------------------------------- telefono: "Pacco consegnato"

local function messaggi(g: any)
    if not g.detto then
        g.detto = true
        local b = scritta or {}
        scritta = nil
        K.consegna(if b.cons then b.cons.dato - b.da else b.vale, b.seconda == true, K.prova()) -- nel primo assalto risponde prova_ok
    end
end
local function vietato(p: string): string?
    local b = K.base
    if not b then
        return "letture assenti"
    elseif b.chiedi("PED::IS_PED_ON_FOOT", "h->b", p) ~= true or b.chiedi("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false) ~= false then
        return "non a piedi"
    end
    local v = numero("ENTITY::GET_ENTITY_SPEED", "h->f32", p)
    if not v or v > 0.1 then
        return "non fermo"
    elseif b.chiedi("PED::IS_PED_SHOOTING", "h->b", p) ~= false or K.mano(p) then
        return "mani occupate"
    end
    for _, h in b.vicini(p, "persona") or {} do
        if b.chiedi("ENTITY::IS_ENTITY_DEAD", "h->b", h) == false and b.chiedi("PED::IS_PED_IN_COMBAT", "h,h->b", h, p) == true then
            return "qualcuno attacca"
        end
    end
    return nil
end
local function ferma_gesto(perche: string, togli: boolean)
    local g = gesto
    if g then
        gesto = nil
        if g.via and togli and K.esiste(g.p) then
            Nativi.prova(TOGLI, "h,b,b->", g.p, true, true)
        end
        messaggi(g)
        scrivi("telefono: " .. perche)
    end
end
local function gesto_passo(p: string, dt: number, libero: boolean)
    local g = gesto
    if not g then
        return
    end
    g.t += dt
    local vita = numero("ENTITY::GET_ENTITY_HEALTH", "h->i32", p)
    if p ~= g.p or K.morto(p) then
        ferma_gesto("interrotto", false) -- il gioco l'ha gia' tolto
    elseif not libero then
        ferma_gesto("missione", true)
    elseif not g.via then
        local no = vietato(p)
        if not no then
            local ok = Nativi.prova(GESTO, "h,u32,i32,b,u32,f32,b->", p, TELEFONO, GESTO_S * 1000, true, 0, 0.0, false)
            g.via, g.t, g.vita = ok, 0, vita
            if not ok then
                ferma_gesto("rifiutato", false)
            end
        elseif g.t >= 5 then
            ferma_gesto("niente gesto, " .. no, false)
        end
    elseif K.base.chiedi("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false) == true
        or K.base.chiedi("PED::IS_PED_GETTING_INTO_A_VEHICLE", "h->b", p) == true then
        ferma_gesto("in auto", false)
    elseif vita and g.vita and vita < g.vita then
        ferma_gesto("colpito", true)
    elseif g.t >= GESTO_S then
        ferma_gesto("fatto", true)
    else
        g.vita = vita or g.vita
        if g.t >= MESSAGGIO_S then
            messaggi(g)
        end
    end
end
-- consegnato senza passare dal baule di un taxi (assalto.luau): quanto vale per Jason, prima di M.fatto
function M.borsa(vale: number, seconda: boolean)
    if scritta and scritta.vale then -- la prima non e' ancora scritta: un messaggio solo per tutte e due
        scritta.vale += vale
    else
        scritta = { vale = vale, seconda = seconda }
    end
end
-- consegnato: Jason prende il telefono e scrive
function M.fatto(p: string)
    prima = false
    if K.jason(p) then
        gesto = { p = p, t = 0 }
    else
        scritta = nil
    end
end
function M.occupato(): boolean -- il messaggio di Jason deve ancora partire
    return prima or gesto ~= nil
end

---------------------------------------------------------------- a ogni giro

-- baule chiuso, o lontano: si dice com'e' andata
local function saluta(p: string?)
    if S.cambiato and K.D.cons then
        local c, D = K.D.cons, K.D
        local piena = math.floor(D.opv * c.pct / 100)
        if c.dato < (S.paga or 0) then
            K.avviso(K.T("baule_ripreso", K.soldi(c.dato)))
        else
            K.avviso(K.T("depositata", K.soldi(D.opv), c.pct, K.soldi(piena))
                .. (if c.dato < piena then K.T("tetto", K.soldi(K.tetto), K.soldi(c.dato)) else ""))
        end
    elseif S.muta then
        K.avviso(K.T("baule_riapri"))
    end
    S.cambiato, S.muta, S.paga = nil, nil, if K.D.cons then K.D.cons.dato else 0
    if prima and p then
        M.fatto(p)
    end
end
local function guarda(p: string, px: number, py: number, dt: number)
    local d = lontano(px, py, M.PUNTO)
    local mano = borse[S.h or ""]
    S.cerca = (S.cerca or 0) - dt
    if S.cerca <= 0 and K.base then -- si cerca di nuovo a ogni apertura
        S.cerca = 1
        if not S.aperto then
            S.taxi = scegli(p, px, py, d)
        end
    end
    local dal_taxi = if S.taxi and K.esiste(S.taxi) then K.base.lontano_da(S.taxi, px, py) else math.huge
    S.vicino = d <= INTORNO or dal_taxi <= INTORNO
    S.al_posto = S.taxi ~= nil and K.base.lontano_da(S.taxi, TAXI.x, TAXI.y) <= 4
    if not S.vicino and not (S.q and mano and (mano.dal_baule or mano.dubbio)) then -- un borsone preso dal baule si segue finche' e' in mano
        chiudi()
        saluta(p)
        via_guardia()
        S.taxi, S.manca = nil, if d > 25 then 0 else S.manca
        return
    end
    if S.taxi and not K.esiste(S.taxi) then
        chiudi()
        S.taxi = nil
    end
    S.manca = if S.al_posto then 0 elseif d < 8 or lontano(px, py, M.DEPOSITO) < 8 then (S.manca or 0) + dt else S.manca or 0
    -- il taxi e' rimasto (roba nel baule, o il gioco non lo lascia togliere): col suo baule il tasto non c'e'. Lo si dice una volta per operazione
    S.resta = if S.al_posto and d < 8 and not S.aperto then (S.resta or 0) + dt else 0
    if S.resta >= 4 then
        S.resta = 0
        local o = pronta()
        if o and M.carico() and not o.consegnato and not o.detto_baule then
            o.detto_baule = true
            K.avviso(K.T("baule_taxi"))
        end
    end
    if K.ritiro() then -- i pezzi li sta togliendo la consegna a mano
        via_guardia()
        return
    end
    local r = if S.taxi then numero(PORTA, "h,i32->f32", S.taxi, BAULE) else nil
    local dietro = d <= DIETRO and S.al_posto or dal_taxi <= DIETRO
    if S.aperto and dietro and r and r >= 0.05 then
        S.ultimo = 0
    elseif not S.aperto and dietro and r and r > 0.2 then
        S.aperto, S.ultimo, S.jason, S.pieno = true, 0, K.jason(p), pieno()
        if carichi[S.taxi] then
            carichi[S.taxi].tolti = nil
        end
        S.paga = if K.D.cons then K.D.cons.dato else 0
        scrivi(ora() .. string.format("aperto, taxi %s", K.base.modello(S.taxi)))
    elseif S.aperto then
        S.ultimo += dt
    end
    annota()
    if S.vicino then -- da quanto non c'e' accanto un'auto sua; e una col baule aperto, o che non si legge
        local vicina, aperta = not S.letta_sua, not S.letta_sua
        for suo in sue do
            if not K.esiste(suo) then
                sue[suo] = nil
            elseif suo ~= S.taxi and not carichi[suo] and K.base and K.base.lontano_da(suo, px, py) <= 10 then
                local rs = numero(PORTA, "h,i32->f32", suo, BAULE)
                vicina, aperta = true, aperta or rs == nil or rs > 0.05
            end
        end
        S.sua = if vicina then 0 else (S.sua or math.huge) + dt
        S.sua_aperta = if aperta then 0 else (S.sua_aperta or math.huge) + dt
    end
    local q, h = borsa(p), K.mano(p)
    if q == nil then
        S.cieca = (S.cieca or 0) + dt
        if S.cieca >= 3 and S.aperto then
            S.muta = true
        end
        return
    end
    S.cieca, S.muta = 0, nil
    if not S.q then
        S.q, S.h, S.basso, S.visto = q, h, table.clone(q), { q = q, h = h }
        return
    end
    local v = S.visto
    if not uguali(v.q, q) or v.h ~= h then
        S.visto, S.attesa = { q = q, h = h }, 0
        for item, n in q do
            S.basso[item] = math.min(S.basso[item], n)
        end
    elseif S.attesa then
        S.attesa += dt
    end
    if S.aperto then
        S.dentro = pieno()
    end
    local meno = S.h ~= nil and h == nil -- qualcosa e' uscito dalla borsa o dalle mani: il baule puo' riempirsi un attimo dopo
    for item, n in S.q do
        meno = meno or h == S.h and q[item] < n
    end
    if S.attesa and S.attesa >= (if S.aperto and not S.dentro and meno then 3 else FERMA) then
        S.attesa = nil
        if not uguali(S.q, q) or S.h ~= h then
            conta(q, h, S.aperto, S.dentro == true)
        else
            S.basso = table.clone(q)
        end
        S.fermo = 0
    end
    -- com'era il baule prima del prossimo movimento
    S.fermo = if S.attesa then 0 else (S.fermo or 0) + dt
    if S.aperto and S.fermo >= 1 then
        S.pieno = S.dentro
    end
    if S.aperto and S.ultimo >= 1 and not S.attesa then
        S.aperto = false
        scrivi(ora() .. "chiuso")
        saluta(p)
    elseif not S.aperto then
        riconta(dt)
        verifica(dt)
        if S.cambiato then
            saluta(p)
        end
    end
end

function M.passo(p: string, px: number, py: number, dt: number, libero: boolean)
    gesto_passo(p, dt, libero)
    S.ritmo = (S.ritmo or 0) + dt
    if S.ritmo < 0.25 then
        return
    end
    local t = S.ritmo
    S.ritmo = 0
    tempo += t
    prezzi()
    if K.D.cons or next(K.D.dubbi) or lontano(px, py, M.PUNTO) <= 30 then -- con quali auto e' arrivato
        local ok, suo = Nativi.prova("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
        S.letta_sua = ok
        if ok and type(suo) == "string" and not sue[suo] and K.esiste(suo) then
            sue[suo] = true
        end
    end
    if lontano(px, py, TAXI) <= 25 then
        posto_passo(p, t)
    elseif libero then
        da_lontano(p, px, py, t)
    end
    if S.p and (S.p ~= p or K.morto(p)) then -- un altro personaggio, o a terra
        chiudi()
        da_dire = nil
        local morto = S.p == p
        saluta(nil)
        if prima then
            prima = false
            messaggi({}) -- niente gesto: arrivano quando torna Jason
        end
        S = { p = if morto then p else nil }
        return
    end
    if K.morto(p) then
        return
    end
    if da_dire then
        da_dire -= t
        if da_dire <= 0 then
            da_dire = nil
            senza_conto += 1
            scrivi("un borsone mai letto e' finito nel baule")
            K.avviso(K.T("borsone_ignoto"))
        end
    end
    if not ripreso then
        ripreso = true
        local ok, l = pcall(vise.storage.get, MEMORIA)
        pcall(vise.storage.set, MEMORIA, {})
        for _, v in if ok and type(l) == "table" then l else {} do
            local h = string.gsub(tostring(v.h), "%x%x", function(x)
                return string.char(tonumber(x, 16) :: number)
            end)
            if #h == 16 and K.base and K.esiste(h) and MODELLI[K.base.modello(h)] then
                local c: any = { lotti = {}, vecchi = {}, pieno_chiuso = v.pieno == true or nil }
                for dove, cosa in { lotti = v.cosa or {}, vecchi = v.vecchia or {} } :: any do
                    local t = {}
                    for k, n in cosa do
                        t[tonumber(k) :: number] = n
                    end
                    if next(t) then
                        c[dove][1] = t
                    end
                end
                carichi[h] = c
                sue[h] = v.usato == true or sue[h] or nil
                scrivi("ritrovato il taxi con " .. elenco(somma(c.lotti)))
            end
        end
    end
    if K.via_taxi and next(carichi) then
        K.via_taxi.passo(K, p, px, py, t, libero, carichi, { x = TAXI.x, y = TAXI.y, modelli = MODELLI,
            porta = function(h: string): number?
                return numero(PORTA, "h,i32->f32", h, BAULE)
            end,
            sua = function(h: string): boolean -- guidata da lui prima di un riavvio, e da allora sempre li'
                return K.D.posto == "suo:" .. tostring(K.base.modello(h))
            end,
            in_taxi = function(): boolean -- alla guida, o non si legge; su un'auto che non e' un taxi no
                if K.base.chiedi("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false) == false then
                    return false
                end
                local ok, sua = Nativi.prova("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
                return not ok or type(sua) ~= "string" or MODELLI[K.base.modello(sua)] == true
            end,
            pagati = function(c: any, tipo: number?): { [number]: number } -- dopo un riavvio i lotti di questa sessione possono essere solo una parte
                if K.D.vecchi == nil and tipo == 8 then
                    return somma(c.vecchi)
                elseif K.D.vecchi == nil then
                    return tutta()
                end
                local t = somma(c.vecchi)
                for k, n in K.D.vecchi do
                    local item = tonumber(k) :: number
                    t[item] = math.max(t[item] or 0, n)
                end
                return t
            end,
            visto = function(h: string): boolean?
                return visto(h, p)
            end,
            svuotato = function()
                K.D.vecchi = {}
                K.segna()
            end,
            usata = function(h: string): boolean -- mai un'auto guidata dal giocatore; se non si sa, come se lo fosse
                local ok, ultima = Nativi.prova("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
                if ok and ultima == h then
                    sue[h] = true
                end
                return not ok or sue[h] == true
            end })
    end
    if lontano(px, py, M.PUNTO) > 30 and not S.q and not next(carichi) and not K.D.cons then
        S.manca, S.taxi, S.p = 0, nil, nil
        return
    end
    local chi = K.chi(p)
    if chi == nil then
        return
    end
    if S.chi and S.chi ~= chi then
        S = { letta_sua = S.letta_sua }
    end
    S.p, S.chi = p, chi
    guarda(p, px, py, t)
end
-- il taxi non c'e': si consegna con il prompt, dietro dove dovrebbe stare
function M.ripiego(): boolean
    if pronta() == nil then
        return false
    elseif S.al_posto then -- il taxi c'e' ma e' vuoto: va bene anche l'Impaler. Con roba contata dentro si usa solo il baule, o si conterebbe male
        return not S.aperto and not M.carico()
    end
    return (S.manca or 0) >= (if K.vuota and K.vuota() then 1.5 else MANCA)
end
-- mezzanotte: quello che e' nel baule l'ha ritirato la polizia (il taxi lo toglie assalto_ritiro, appena Jason e' lontano)
function M.mezzanotte()
    chiudi()
    invecchia()
    K.D.baule, K.D.opv, K.D.cons, K.D.ripresi = {}, 0, nil, {}
    for _, c in carichi do
        c.tieni, c.letture, c.perche, c.riletto = nil, nil, nil, nil
    end
    S.cambiato, S.paga = nil, 0
end
-- c'e' refurtiva di questa operazione mai contata, nel baule o in mano (la tracolla la legge assalto.luau). Nel dubbio si'
function M.resta(p: string): boolean
    if da_dire or senza_conto > 0 or next(sparsi) then
        return true
    end
    local h = K.mano(p)
    local info = if h then borse[h] else nil
    if h and not info then
        return true
    end
    return info ~= nil and not info.dal_baule and not info.dubbio and (info.cosa == nil or next(info.cosa) ~= nil)
end
-- di sicuro ce n'e' adesso: in un borsone in mano gia' contato, o in uno appena messo nel baule che si sta contando
function M.certa(p: string): boolean
    local h = K.mano(p)
    local info = if h then borse[h] else nil
    return da_dire ~= nil or (info ~= nil and not info.dal_baule and not info.dubbio and next(info.cosa or {}) ~= nil)
end
function M.op_chiusa()
    if K.D.cons then
        K.D.cons.chiusa = true
    end
end
-- comincia un'altra operazione: quello che hai in mano, o che sta nel taxi senza essere mai stato contato, non e' suo
function M.nuova_op()
    chiudi()
    for item, n in sparsi do
        piu(miei, item, n)
    end
    sparsi, da_dire, senza_conto = {}, nil, 0
    for _, info in borse do
        if info.cosa and not info.dentro then
            info.gia = info.gia or {}
            for item, n in info.cosa do
                info.gia[item] = (info.gia[item] or 0) + n
            end
            info.cosa = {}
        end
    end
end
-- caricata un'altra partita
function M.scorda()
    if gesto then
        gesto.detto = true
        ferma_gesto("partita cambiata", true)
    end
    S, borse, sparsi, ignoti, prima, scritta = {}, {}, {}, 0, false, nil
    da_dire, senza_conto = nil, 0
    posati, carichi, miei, tolti = {}, {}, {}, {}
    vuoti, vuoto_n, prove, V = 0, 0, 0, {}
    L = { t = 0, prove = 0 }
end
function M.via()
    chiudi()
    if prima then
        prima = false
        messaggi({})
    end
    ferma_gesto("script tolto", true)
    if K.via_taxi then
        K.via_taxi.via(carichi)
    end
    local l = {}
    for h, c in carichi do
        local cosa, vecchia = {}, {}
        for item, n in somma(c.lotti) do
            cosa[tostring(item)] = n
        end
        for item, n in somma(c.vecchi) do
            vecchia[tostring(item)] = n
        end
        local cifre = string.gsub(h, "[%z\1-\255]", function(x)
            return string.format("%02x", string.byte(x))
        end)
        table.insert(l, { h = cifre, cosa = cosa, vecchia = vecchia, pieno = c.pieno_chiuso == true, usato = sue[h] == true })
    end
    pcall(vise.storage.set, MEMORIA, l)
end

return M
