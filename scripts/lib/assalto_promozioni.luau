-- Le promozioni: a ogni grado nuovo Hargrove vuole vedere Jason di persona, di notte, ogni volta in un posto diverso. Il prossimo ordine
-- arriva sul telefono dopo che Jason se n'e' andato (chiesto dall'utente il 27/12: detto li' non aveva la voce), mai davanti a lui.
-- La scena e' quella del primo incontro (assalto_incontro.luau), con un altro posto e altre battute.
-- Grado e percentuale cambiano subito alla consegna; Hargrove ne parla solo ATTESA ore di gioco dopo (D.prom.dal = da quando), e intanto non da' ordini.
-- Qui c'e' solo l'incontro. Non scade, e se Jason se ne va si rifa'.
-- Se Jason e' al posto giusto, di notte, e Hargrove non arriva per un minuto in tutto (D.prom.su, contato anche tra una visita e l'altra), o la scena
-- non riesce per 5 volte, si rinuncia: parte il messaggio e gli ordini vanno avanti.
-- D.prom.gr = l'ultimo grado di cui si e' parlato; D.prom.att = grado dell'incontro che aspetta (niente ordini nel frattempo).
-- Senza il posto di quel grado l'incontro non c'e': parte il messaggio grado_N e gli ordini vanno avanti.
local M: any = {}
local K: any, A: any, Incontro: any, Incarichi: any = nil, nil, nil, nil

-- I POSTI, uno per grado (2-5). LI SCEGLIE L'UTENTE IN GIOCO: finche' mancano, niente incontro.
--   nome = quello che va in {luogo}, da solo, senza preposizione. dir in radianti
--   stanier = { x, y, z, dir }, entro 150 metri da Hargrove; senza, niente auto
--   apertura = { righe = { id... }, gira } battute prima di grN_01, quante se ne vuole e di chiunque; gira = a quale Hargrove si volta (senza, la
--   seconda). Senza apertura la prima, di spalle, e' grN_01
--   alto = e' su un tetto: Jason sotto non e' vicino, Hargrove si crea solo con il tetto caricato, e dopo aver parlato resta li' invece di andarsene
--   ore = { dalle, alle, avviso, domani } se non sono le solite 21-5: devono dirlo anche il messaggio grN_msg e l'avviso di chi arriva fuori orario.
--     Basta arrivare prima della fine: con Jason entro 60 metri, o la scena gia' cominciata, l'ora non conta piu'
--   resta = dopo aver parlato non se ne va a piedi (li' c'e' l'acqua): sparisce quando Jason e' lontano e non guarda
M.POSTI = {
    [2] = { nome = { it = "Tetto della torre ovest, Heatcliff Heights, Catalan Island", en = "West tower roof, Heatcliff Heights, Catalan Island",
            es = "Azotea de la torre oeste, Heatcliff Heights, Catalan Island", fr = "Toit de la tour ouest, Heatcliff Heights, Catalan Island",
            de = "Dach des Westturms, Heatcliff Heights, Catalan Island", pt = "Terraço da torre oeste, Heatcliff Heights, Catalan Island" },
        hargrove = { x = 274.935, y = 1109.169, z = 62.015, dir = 2.2600 }, alto = true, -- ci si sale con l'ascensore dalla hall, a piedi: niente auto
        apertura = { righe = { "gr2_00", "gr2_00b", "gr2_00c", "gr2_00d" }, gira = 3 } },
    -- terra battuta davanti a un capannone abbandonato, sopra l'aeroporto: ci si arriva in macchina
    [3] = { nome = { it = "Il capannone sulla collina, a ovest dell'aeroporto", en = "The shed on the hill, west of the airport",
            es = "La nave de la colina, al oeste del aeropuerto", fr = "Le hangar sur la colline, à l'ouest de l'aéroport",
            de = "Der Schuppen auf dem Hügel, westlich vom Flughafen", pt = "O galpão no morro, a oeste do aeroporto" },
        hargrove = { x = -4223.854, y = -76.052, z = 38.944, dir = 4.2772 }, stanier = { x = -4233.10, y = -85.54, z = 38.55, dir = math.rad(5.0) },
        apertura = { righe = { "gr3_00", "gr3_00b", "gr3_00c" }, gira = 3 } },
    -- una spiaggia di sabbia in fondo a uno sterrato: guarda l'acqua. La Stanier e' otto metri dietro di lui (la quota e' di un fuoristrada: si assesta da sola)
    [4] = { nome = { it = "La spiaggia in fondo allo sterrato, a Catalan Key", en = "The beach at the end of the dirt road, Catalan Key",
            es = "La playa al final del camino de tierra, Catalan Key", fr = "La plage au bout du chemin de terre, Catalan Key",
            de = "Der Strand am Ende des Feldwegs, Catalan Key", pt = "A praia no fim da estrada de terra, Catalan Key" },
        hargrove = { x = -340.488, y = -2145.489, z = 2.236, dir = 2.0014 }, stanier = { x = -332.53, y = -2146.81, z = 2.10, dir = math.rad(97.1) }, resta = true,
        apertura = { righe = { "gr4_00", "gr4_00b", "gr4_00c", "gr4_00d", "gr4_00e", "gr4_00f", "gr4_00g" }, gira = 3 } },
    -- il cantiere nautico (scelto il 27/12). z = stima dalla foto, DA VEDERE IN GIOCO: terreno circa 1.57, Stanier 0.66 piu' su. Il terreno si rilegge ogni
    -- volta prima di creare l'auto (FARE.terra in assalto_incontro.luau): questa vale se non si legge.
    -- accanto = un mezzo vuoto e fermo li' vicino va bene, se il suo ingombro non tocca l'auto, Hargrove o la cassa: li' c'e' un idrovolante. Hargrove e' appoggiato all'auto: lui, la cassa e il pulsante si calcolano da qui (assalto_brindisi.luau).
    -- All'alba. Per la prima volta Jason gli arriva davanti, e Hargrove guarda gia' verso di lui
    [5] = { nome = { it = "Southwind, Sherwin Boatworks", en = "Southwind, Sherwin Boatworks" },
        stanier = { x = -6325.39, y = -6640.48, z = 2.23, dir = math.rad(-67.0) },
        accanto = true,
        ore = { 4, 8, avviso = "alba_no", domani = "domani_alba" } },
} :: { [number]: any }
-- Comandante. birra = quanti secondi ha Jason per prenderne una; se = vale solo se l'ha presa, o no
local BRINDISI = { { id = "gr5_00" }, { id = "gr5_00b" }, { id = "gr5_00c" }, { id = "gr5_00d" }, { birra = 15 }, { id = "gr5_00g", se = true },
    { id = "gr5_00e", se = false }, { id = "gr5_00f", se = false } } :: { any }

local RIGHE = { [2] = 9, [3] = 8, [4] = 9, [5] = 10 } -- gr2_01 ... gr2_09
local PRIMA = { gr5_07 = 1.5 } :: { [string]: number } -- secondi di silenzio prima
local ASPETTA, QUI = 60, 60 -- secondi al posto senza Hargrove, prima di rinunciare; metri dal punto
local ANDATO = 60 -- metri da Hargrove, finito l'incontro: da li' Jason se n'e' andato e arriva l'ordine
local LIBERO = 60 -- secondi con Jason li' e il posto dell'auto occupato: poi la scena da Comandante si fa in piedi, senza auto
local SEMPRE = { 0, 24 }
local ATTESA = 12 * 60 -- minuti di gioco tra l'operazione e il messaggio della promozione (chiesto dall'utente il 27/12: subito non era credibile)
local VISITA = 120 -- secondi li' con il posto occupato: per oggi basta. La seconda volta, in un altro giorno, il messaggio
local PROVE = 5 -- scene non riuscite in questa sessione: poi il messaggio al posto dell'incontro

local S: any = {} -- solo di questa sessione: { creo, scena, calma, pausa, no, saluto = il posto dell'incontro appena finito }

local suolo, normale = buffer.create(16), buffer.create(16)
local function scrivi(t: string)
    K.log("promozioni: " .. t)
end
function M.posto(g: number?): any
    local q = if g then M.POSTI[g] else nil
    if g == 5 and q and q.nome and q.stanier and Incontro and Incontro.Brindisi then
        return { nome = q.nome, stanier = q.stanier, hargrove = Incontro.Brindisi.appoggio(q.stanier), cofano = true, davanti = true, resta = true, ore = q.ore, accanto = q.accanto }
    end
    return if g ~= 5 and q and q.nome and q.hargrove then q else nil
end
-- il nome del posto per un messaggio gr2_msg ... gr5_msg, o nil
function M.luogo(id: string, lingua: string): string?
    local q = M.posto(tonumber(string.match(id, "^gr(%d)_msg$") or ""))
    return if q then q.nome[lingua] or q.nome.en else nil
end

local function finito(perche: string)
    K.D.prom.att, K.D.prom.su, K.D.prom.vis = nil, nil, nil
    S = {}
    A.via_segno()
    A.nuovo_passo()
    Incontro.stelle = false
    scrivi(perche)
    K.salva()
end
local function per_messaggio(g: number, perche: string)
    K.scarta("gr" .. g .. "_msg") -- se non e' ancora arrivato
    K.manda("grado_" .. g)
    finito("grado " .. g .. " detto per messaggio: " .. perche)
end
local function promosso(g: number)
    local P = K.D.prom
    P.gr, P.dal = g, nil
    K.scarta("gr") -- due gradi insieme: conta l'ultimo
    if Incontro.incontro() then
        Incontro.ferma("un altro grado")
    end
    if not M.posto(g) then
        per_messaggio(g, "il posto dell'incontro non e' ancora scelto")
        return
    end
    finito("grado " .. g .. ": Hargrove lo vuole vedere")
    P.att = g
    K.manda("gr" .. g .. "_msg")
    K.salva()
end
-- true = dall'operazione sono passate abbastanza ore. Vale anche dopo un caricamento
local function atteso(g: number): boolean
    local P, t = K.D.prom, A.adesso()
    if not t then
        return false
    end
    if not P.dal or t < P.dal and A.passati(P.dal, t) == 0 then -- appena promosso, o orologio tornato indietro
        P.dal = t
        scrivi(string.format("grado %d: Hargrove ne parla tra %d ore di gioco", g, ATTESA // 60))
        K.salva()
    end
    return A.passati(P.dal, t) >= ATTESA
end
-- promosso, e non l'ha ancora saputo da lui: niente ordini nel frattempo
-- lo stesso finche' Jason e' ancora li' dopo l'incontro
function M.in_attesa(): boolean
    return K.grado() > (K.D.prom.gr or 0) or S.saluto ~= nil
end
-- finito l'incontro: l'ordine parte quando Jason se n'e' andato, a qualunque ora. Se si ricarica prima, arriva come gli altri (giorno_dopo)
local function saluto_passo(p: string)
    local q, o = S.saluto, K.op()
    if o and not o.consegnato then -- da Comandante ne ha gia' cominciata una sua: il prossimo ordine la mattina dopo la consegna
        S.saluto = nil
        return
    end
    if Incontro.uscita() and not (q.alto or q.resta) then -- se ne sta andando a piedi: puo' essere accanto a Jason anche lontano da li'
        return
    end
    local da, su = Incontro.base.lontano_da(p, q.hargrove.x, q.hargrove.y), if q.alto then Incontro.dislivello(p, q.hargrove.z) else 0
    if da == math.huge or su == math.huge or (da < ANDATO and su <= Incontro.SOTTO) then
        return
    end
    S.saluto = nil
    local ordine = if K.D.inc.stato ~= "offerto" then Incarichi.prossimo() else nil
    if ordine then
        Incarichi.dai(ordine, "Jason se n'e' andato dall'incontro")
    end
end
-- le battute del grado g
function M.righe(g: number): any
    local l: any, A0 = if g == 5 then table.clone(BRINDISI) else {}, if g == 5 then nil else M.posto(g).apertura
    for _, id in if A0 then A0.righe else {} do
        table.insert(l, { id = id })
    end
    l.gira = if A0 then A0.gira else nil
    for i = 1, RIGHE[g] do
        local id = string.format("gr%d_%02d", g, i)
        table.insert(l, { id = id, prima = PRIMA[id] or (if i == 1 and #l > 0 then 1 else nil), prima_presa = if id == "gr5_01" then 3 else nil })
    end
    return l
end
local function non_riuscita(g: number)
    S.no, S.pausa = (S.no or 0) + 1, 5
    if S.no >= PROVE then
        per_messaggio(g, "la scena non riesce")
    end
end

-- in piedi vicino al posto dell'auto V: davanti a lui, se no tutt'attorno, fino a 9 metri. Mai a meno di 3 metri da un'auto o addosso a Jason, ne' dove si
-- scende di piu' di un metro (un bordo, l'acqua) o c'e' troppa pendenza. nil = non c'e' posto
local function in_piedi(p: string, H: any, V: any): any
    local auto, gente = Incontro.base.vicini(p, "auto"), Incontro.base.vicini(p, "persona") or {}
    local punti: { any } = {}
    for k = 0, 2 do
        table.insert(punti, { H.x - math.sin(H.dir) * k * 1.5, H.y + math.cos(H.dir) * k * 1.5 })
    end
    for raggio = 3, 9, 2 do
        for i = 0, 7 do
            local a = V.dir + i * math.pi / 4
            table.insert(punti, { V.x - math.sin(a) * raggio, V.y + math.cos(a) * raggio })
        end
    end
    for _, n in if auto then punti else {} do
        local q = { x = n[1], y = n[2], z = H.z, dir = H.dir }
        local ok, c_e = Incontro.base.call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "v3,buf,buf->b", q.x, q.y, q.z + 0.5, suolo, normale)
        local libero = Incontro.base.lontano_da(p, q.x, q.y) >= 2
        if ok and c_e == true then
            local terra, dritta = buffer.readf32(suolo, 0), buffer.readf32(normale, 8)
            libero = libero and math.abs(terra - (H.z - 1)) <= 1 and (dritta <= 0 or dritta >= 0.9)
            q.z = terra + 1
        end
        for _, h in auto do
            libero = libero and Incontro.base.lontano_da(h, q.x, q.y) >= 3
        end
        for _, h in gente do -- anche i corpi
            libero = libero and Incontro.base.lontano_da(h, q.x, q.y) >= 1.5
        end
        if libero then
            return q
        end
    end
    return nil
end
-- true: si e' rinunciato
local function aspettato(p: string, dt: number, g: number, q: any): boolean
    local P, H = K.D.prom, q.hargrove
    local ora = Incontro.base.numero("CLOCK::GET_CLOCK_HOURS", "->i32")
    local alto = Incontro.dislivello(p, H.z)
    if S.occupato or S.basta or (A.quiete and A.quiete.attivo()) or Incontro.stelle or (ora and not S.in_ora and not A.e_ora(ora, q.ore)) or alto > Incontro.SOTTO or Incontro.base.lontano_da(p, H.x, H.y) > QUI then
        return false
    end
    local prima = P.su or 0
    P.su = prima + dt
    if P.su >= ASPETTA then
        local _, _, z = Incontro.base.pos(p)
        local suolo = A.R().suolo
        scrivi(string.format("Hargrove non arriva: pavimento letto %s, voluto %.2f, Jason a quota %.2f",
            if suolo then string.format("%.2f", suolo) else "no", H.z - 1, z))
        per_messaggio(g, "Hargrove non riesce ad arrivare")
        return true
    elseif prima // 10 ~= P.su // 10 then
        K.salva()
    end
    return false
end

-- il posto resta occupato (un'auto, un corpo) per VISITA secondi, o qualcuno si batte li' da cinque minuti: con Jason li' si smette per oggi. La prima volta glielo si dice e l'incontro
-- resta; la seconda, in un altro giorno, il messaggio: elenco e ordini non restano mai fermi. true = si e' rinunciato
local function visita(dt: number, g: number, q: any, da: number): boolean
    local ora = Incontro.base.numero("CLOCK::GET_CLOCK_HOURS", "->i32")
    local guai = A.quiete ~= nil and A.quiete.disturbato()
    if da > QUI or S.basta or Incontro.stelle or not (S.occupato or guai) or not (S.in_ora or (ora and A.e_ora(ora, q.ore))) then
        return false
    end
    if not guai then -- il tempo della rissa non conta: dopo si cerca prima un posto libero
        S.visita = (S.visita or 0) + dt
    end
    if (S.visita or 0) < VISITA and not (guai and A.quiete.troppo()) then
        return false
    end
    local P = K.D.prom
    S.basta = true
    if P.vis and P.vis ~= K.D.giorni then
        per_messaggio(g, "posto occupato anche la seconda volta")
        return true
    end
    scrivi("posto occupato: Jason deve tornare un altro giorno")
    if not P.vis then
        P.vis = K.D.giorni
        K.obiettivo(if q.ore then q.ore.domani else "domani_sera")
        K.salva()
    end
    return false
end

function M.passo(p: string, dt: number)
    local P, g = K.D.prom, K.grado()
    if g ~= P.gr and not K.occupato() then
        if g > P.gr then
            if atteso(g) then
                promosso(g)
            end
        else
            P.gr, P.dal = g, nil
        end
    end
    if S.saluto then
        saluto_passo(p)
    end
    g = P.att
    if not g then
        return
    end
    local q = M.posto(g)
    if not q then
        per_messaggio(g, "il posto dell'incontro non c'e' piu'")
        return
    end
    local H, o = q.hargrove, K.op()
    local da = Incontro.base.lontano_da(p, H.x, H.y)
    if q.alto and Incontro.dislivello(p, H.z) > Incontro.PIANO then -- sotto, o su un altro piano: il segno resta
        da = math.max(da, 60)
    end
    Incontro.stelle = (Incontro.base.numero("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", p) or 0) > 0
    A.segno_passo(dt)
    if q.ore then -- arrivato in tempo: da qui l'ora non conta piu', finche' non se ne va
        local ora = Incontro.base.numero("CLOCK::GET_CLOCK_HOURS", "->i32")
        if da > QUI + 40 then
            S.in_ora = nil
        elseif da <= QUI and ora and A.e_ora(ora, q.ore) then
            S.in_ora = true
        end
    end
    if S.scena then
        local e = Incontro.esito()
        if e == "finito" then
            finito("incontro del grado " .. g .. " finito")
            S.saluto = q
        elseif e or not Incontro.incontro() then -- lontano, colpo, perso
            S.scena, S.calma = nil, e == "colpo"
            scrivi("incontro da rifare: " .. (e or "scena tolta"))
            if e ~= "colpo" and e ~= "lontano" and e ~= "guai" and not Incontro.da_vicino then -- sparito, caduto, morto; successo da lontano non conta. guai = una rissa li' vicino
                non_riuscita(g)
            end
        else
            A.segno_incontro(da, H)
        end
        return
    elseif S.creo then
        if aspettato(p, dt, g, q) then
            Incontro.ferma("non arriva")
            return
        elseif Incontro.occupato() then
            A.segno_incontro(da, H)
            return
        end
        S.creo = nil
        if Incontro.incontro() then
            S.scena, P.su, S.occupato, S.visita = true, nil, nil, nil
        elseif Incontro.occupata then -- un'auto parcheggiata li': non e' colpa della scena, si aspetta che il posto si liberi
            S.occupato, S.pausa = S.occupato or 0, 5
        elseif da > Incontro.CERTO and not q.alto then -- da lontano non conta: si riprova da vicino
            S.pausa = 5
        else
            non_riuscita(g)
        end
        return
    end
    if K.in_coda("gr" .. g .. "_msg") then -- prima si legge il messaggio
        return
    end
    A.segno_incontro(da, H)
    if S.calma then -- ha sparato o colpito: Hargrove torna solo dopo che Jason si e' allontanato, o e' sceso
        S.calma = Incontro.uscita() or (da <= Incontro.fuori(q.alto) and not (q.alto and Incontro.dislivello(p, H.z) > Incontro.SOTTO))
        return
    end
    if da > Incontro.fuori(q.alto) then -- la prossima volta si ricomincia da capo
        S.occupato, S.visita, S.basta = nil, nil, nil
    elseif S.occupato and da <= QUI and not Incontro.stelle and not (A.quiete and A.quiete.disturbato()) then
        S.occupato += dt
    end
    if visita(dt, g, q, da) or S.basta then
        return
    end
    S.pausa = (S.pausa or 0) - dt
    if (o and not o.consegnato) or aspettato(p, dt, g, q) then
        return
    elseif S.pausa > 0 then
        if A.quiete and not Incontro.stelle then
            A.quiete.passanti(p, H, dt, da)
        end
        return
    end
    A.avvicina(p, dt, H, q.stanier, function(senza: boolean)
        local V, cofano = q.stanier, q.cofano
        if S.occupato and S.occupato >= LIBERO then
            local libero = in_piedi(p, H, V)
            if not libero then -- anche li' attorno e' pieno
                S.pausa = 5
                return
            end
            scrivi("il posto dell'auto resta occupato: Hargrove in piedi")
            H, V, cofano = libero, nil, nil
            S.occupato = nil
        end
        S.creo = true
        if not q.alto then -- solo per il log: e' la sabbia o l'acqua? Lui sta comunque alla quota scelta
            local ok, c_e = Incontro.base.call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "v3,buf,buf->b", H.x, H.y, H.z + 0.5, suolo, normale)
            scrivi(string.format("terreno letto %s, voluto %.2f", if ok and c_e == true then string.format("%.2f", buffer.readf32(suolo, 0)) else "no", H.z - 1))
        end
        Incontro.crea_scena(p, false, senza, { hargrove = H, stanier = V, alto = q.alto, resta = q.resta, cofano = cofano, accanto = q.accanto, davanti = q.davanti, battute = M.righe(g) })
    end, q.alto, false, if S.in_ora then SEMPRE else q.ore)
end

-- missione, Lucia, script tolto, partita cambiata: la scena l'ha gia' tolta assalto_intro
function M.ferma()
    S = { no = S.no, saluto = S.saluto }
end
-- mentre c'e' la scena la Montagne in regalo aspetta: togliendola si toglierebbe anche Hargrove
function M.aperta(): boolean
    return S.creo == true or S.scena == true
end
function M.scorda() -- un'altra partita
    S = {}
end
function M.inizia(k: any, attrezzi: any, incarichi: any)
    K, A, Incarichi, Incontro = k, attrezzi, incarichi, attrezzi.Incontro
    A.promozioni = M
end

return M
