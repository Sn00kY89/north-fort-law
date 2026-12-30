-- Il giorno del primo assalto: base, prova, consegna. Comincia finito il riposo, con l'ordine
-- di Hargrove, e finisce con la prima refurtiva consegnata: da li' la fase e' attivo. Le fasi girano dentro assalto_intro.luau: due volte
-- al secondo, solo con Jason libero, vivo e fuori dalle missioni.
-- Dove si e' arrivati sta in D.inc: covo = il covo assegnato, stato =
--   in base: taxi (torna alla Paradise Taxi), gente (i dipendenti), tenuta (vestirsi nella roulotte)
--   in prova: via (si puo' cominciare), attesa (andata male: si riprova dopo qualche ora di gioco, contata in D.intro.rip e ora)
-- Sulle persone solo letture: i dipendenti sono del gioco, non si creano, non si muovono e non si tolgono.
-- L'ordine non scade: l'assalto comincia quando Jason si mette la tenuta, e se la toglie prima di sparare torna ad aspettare
-- (assalto_ordine.luau). Fino ad allora niente obiettivi ne' segni: l'icona della Paradise Taxi sta sempre sulla mappa.
-- K = quello di assalto_intro piu': ordine (assalto_ordine), op(), termina(), covi(), chiuso(covo) -> "ripulito" | "vuoto" | nil, in_tenuta(), nome(covo),
-- gang(h), nostro(h), jason(p), intorno(covo) (scrive nel log chi c'e'), punti_base() (mette lo spogliatoio se manca; si consegna nel taxi),
-- posa() (chiude l'operazione senza avvisi), occupato() (il messaggio della consegna deve ancora partire)
local Incontro: any, base: any = nil, nil -- quelli di assalto_intro, dati da M.inizia
local chiedi: any, esiste: any, pos: any, dist: any = nil, nil, nil, nil

local M: any = {}
local K: any = nil
local A: any = nil -- gli attrezzi di assalto_intro: Incontro, FASI, R(), vai, segna, via_segno, conta

M.PRIMO = "San4San - La Perle 3" -- lo smercio di sneaker, deciso dall'utente: sempre lui per primo
local GANG = "San4San" -- se e' vuoto o gia' chiuso, un altro suo
M.CENTRO = { x = -2379.93, y = 486.12, z = 3.37 } -- Paradise Taxi: da qui si contano i dipendenti (seduti fuori) e ci sta l'icona. Fino al 28/12 era lo spogliatoio
M.SPOGLIATOIO = { x = -2678.66, y = 589.13, z = 4.044 } -- la roulotte: davanti all'armadietto, come in assalto_arredo.luau
local ARRIVO = 30 -- metri dalla serranda
local DENTRO = 15 -- metri dalla Paradise Taxi: qui si cercano i dipendenti
local VICINO, LONTANO = 5, 12 -- metri dal dipendente: si comincia a parlare, ci si interrompe
local NESSUNO, VISTO = 20, 40 -- secondi: nessuno in giro, oppure c'e' ma Jason non gli si avvicina
local RIPROVA = 6 * 60 -- minuti di gioco dopo una prova andata male
local CIECO = 60 -- secondi di sparatoria senza vedere una gang conosciuta
local FERMO = 15 * 60 -- secondi nello stesso passo prima di "Vai avanti" in F4
local DIP = { "dip_01", "dip_02", "dip_03", "dip_04" }

local function scrivi(t: string)
    K.log("intro: " .. t)
end
-- un passo dentro la fase. pausa = secondi prima dell'obiettivo: prima si legge il messaggio
local function passo(stato: string, pausa: number, perche: string?)
    local R = A.R()
    K.D.inc.stato = stato
    A.nuovo_passo()
    R.mostrato, R.pausa, R.fermo, R.aiuto = nil, pausa, 0, nil
    R.solo, R.visto_t, R.gente_t, R.ora_t = 0, 0, 0, 0
    scrivi("passo " .. stato .. (if perche then ", " .. perche else ""))
    K.salva()
end
local function fase(f: string, stato: string, pausa: number, perche: string?)
    A.via_segno()
    K.D.inc.stato = stato -- prima di vai, che salva: fase e passo vanno insieme
    A.vai(f, perche)
    passo(stato, pausa)
end
local function obiettivo(id: string)
    local R = A.R()
    if R.mostrato ~= id then
        R.mostrato = id
        K.obiettivo(id)
    end
end
local function assegnato(): any -- il covo di D.inc
    for _, c in K.covi() do
        if c.nome == K.D.inc.covo then
            return c
        end
    end
    return nil
end
-- l'operazione aperta, se e' quella del covo assegnato
local function operazione(): any
    local o = K.op()
    return if o and o.covo.nome == K.D.inc.covo then o else nil
end
-- sceglie il covo e lo ordina. false: adesso i San4San sono tutti chiusi
local function assegna(p: string?): boolean
    local scelto, meno = nil, math.huge
    local x, y = nil, 0
    if p then
        x, y = pos(p)
    end
    for _, c in K.covi() do
        if c.gang == GANG and not K.chiuso(c) then
            local d = if c.nome == M.PRIMO and not K.D.inc.covo then -1 elseif x then dist(x, y, c.x, c.y) else 0
            if d < meno then
                scelto, meno = c, d
            end
        end
    end
    if not scelto then
        if not A.R().chiusi then -- si riprova ogni 2 secondi: una riga sola
            A.R().chiusi = true
            scrivi("nessun covo San4San aperto")
        end
        return false
    end
    K.D.inc.covo, A.R().chiusi = scelto.nome, nil
    scrivi("covo assegnato: " .. scelto.nome)
    K.manda("prova_ordine", { covo = scelto.nome })
    return true
end

-- finito il riposo
function M.comincia()
    local c = K.D.inc
    c.covo, c.testo = nil, nil
    K.punti_base()
    assegna(base.me())
    fase("base", "taxi", 8)
end
local function comincia_prova(perche: string)
    if not K.D.inc.covo then
        assegna(base.me())
    end
    fase("prova", if K.D.inc.covo then "via" else "attesa", 8, perche)
end
local function finita(perche: string, ok: boolean)
    local c = K.D.inc
    A.via_segno()
    if ok then
        K.manda("prova_ok")
    end
    c.stato, c.ultimi, c.covo = "riposo", { c.covo }, nil
    K.D.intro.rip, K.D.intro.ora = nil, nil
    K.D.prom.g = K.D.giorni -- il prossimo ordine domani (assalto_incarichi)
    K.ordine.chiudi()
    A.vai("attivo", perche)
end
local function fallita(perche: string)
    K.D.intro.rip, K.D.intro.ora = nil, nil
    if K.D.intro.fase ~= "prova" then
        fase("prova", "attesa", 0, perche)
    else
        A.via_segno()
        passo("attesa", 0, perche)
    end
    K.manda("prova_fallita")
end

---------------------------------------------------------------- base

-- uno che lavora li': vivo, a piedi, tranquillo; non un agente, non una gang, non dei nostri
local function dipendente(p: string, h: string): boolean
    return chiedi("ENTITY::IS_ENTITY_DEAD", "h->b", h) == false and chiedi("PED::IS_PED_HUMAN", "h->b", h) ~= false
        and chiedi("PED::_IS_PED_A_COP", "h->b", h) == false and chiedi("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", h, false, false, false) == false
        and chiedi("PED::IS_PED_IN_COMBAT", "h,h->b", h, p) == false and not K.gang(h) and not K.nostro(h)
end
local function zitta()
    local d = A.R().parla
    if d then
        A.R().parla = nil
        Incontro.taci()
        if d.sub then
            pcall((vise :: any).subtitle.clear, d.sub)
        end
        if K.voce then
            pcall(K.voce, nil)
        end
    end
end
local function dopo_la_gente(perche: string)
    zitta()
    if K.in_tenuta() then
        passo("tenuta", 0, perche)
        return
    end
    K.manda("gui_tenuta")
    passo("tenuta", 8, perche)
end
local function dialogo(p: string, dt: number)
    local d = A.R().parla
    local x, y = pos(p)
    local hx, hy = pos(d.h)
    if not esiste(d.h) or not x or not hx or dist(x, y, hx, hy) > LONTANO or not dipendente(p, d.h)
        or chiedi("PED::IS_PED_SHOOTING", "h->b", p) == true then
        dopo_la_gente("dialogo interrotto alla battuta " .. d.i)
        return
    end
    if Incontro.sola then -- la voce non ha finito
        return
    end
    d.t -= dt
    if d.t > 0 then
        return
    end
    d.i += 1
    if not DIP[d.i] then
        dopo_la_gente("i dipendenti lo conoscono")
        return
    end
    local parte = false
    d.sub, d.t, parte = Incontro.dice(DIP[d.i], "Paradise Taxi", d.h, d.muta)
    if parte then -- il sottotitolo lo toglie la voce, quando finisce
        d.sub, d.t = nil, 0
    end
end
local function gente(p: string, dt: number)
    local R = A.R()
    if R.parla then
        dialogo(p, dt)
        return
    end
    local x, y, z = pos(p)
    local S = M.CENTRO
    if x and dist(x, y, S.x, S.y) > 60 and K.in_tenuta() then -- se n'e' andato gia' vestito
        dopo_la_gente("andato via in tenuta")
        return
    end
    if not x or dist(x, y, S.x, S.y) > DENTRO or math.abs(z - S.z) > 4 or chiedi("PED::IS_PED_ON_FOOT", "h->b", p) ~= true then
        return
    end
    R.gente_t = (R.gente_t or 0) - dt
    if R.gente_t > 0 then
        return
    end
    R.gente_t = 1
    local chi, meno = nil, math.huge
    for _, h in base.vicini(p, "persona") or {} do
        local hx, hy, hz = pos(h)
        if hx and dist(hx, hy, S.x, S.y) <= DENTRO and math.abs(hz - S.z) <= 4 then
            local d = dist(x, y, hx, hy)
            if d < meno and dipendente(p, h) then
                chi, meno = h, d
            end
        end
    end
    if not chi then
        R.solo = (R.solo or 0) + 1
        if R.solo >= NESSUNO then
            K.manda("dip_nessuno")
            dopo_la_gente("nessun dipendente")
        end
        return
    end
    R.solo = 0
    if meno <= VICINO then
        scrivi("dipendente: " .. base.modello(chi))
        -- la voce registrata e' di un uomo: con una donna, o se non si legge, tutto il dialogo resta scritto
        R.parla = { h = chi, i = 0, t = 0, muta = chiedi("PED::IS_PED_MALE", "h->b", chi) ~= true }
        dialogo(p, 0)
        return
    end
    obiettivo("ob_dipendenti")
    R.visto_t = (R.visto_t or 0) + 1
    if R.visto_t >= VISTO then
        dopo_la_gente("non si e' avvicinato ai dipendenti")
    end
end
-- da troppo tempo nello stesso passo, e solo mentre e' li' a farlo (entro m metri da q): si puo' andare avanti da F4
local function fermo(dt: number, p: string, q: any, m: number)
    local R = A.R()
    if base.lontano_da(p, q.x, q.y) > m then
        return
    end
    R.fermo = (R.fermo or 0) + dt
    if R.fermo >= FERMO and not R.aiuto then
        R.aiuto = "f4_avanti"
        scrivi("fermo da un quarto d'ora: Vai avanti in F4")
    end
end
local function in_pausa(dt: number): boolean
    local R = A.R()
    R.pausa -= dt
    return R.pausa > 0
end
local function fase_base(_I: any, p: string, dt: number)
    fermo(dt, p, if K.D.inc.stato == "tenuta" then M.SPOGLIATOIO else M.CENTRO, ARRIVO)
    if in_pausa(dt) then
        return
    end
    local stato = K.D.inc.stato
    if K.in_tenuta() and stato ~= "tenuta" and not A.R().parla then -- l'aveva gia' quando e' arrivato l'ordine, o se l'e' messa senza aspettare i dipendenti
        comincia_prova("tenuta addosso, passo " .. tostring(stato))
        return
    end
    if stato == "gente" then
        gente(p, dt)
    elseif stato == "tenuta" then
        if K.in_tenuta() then
            comincia_prova("tenuta addosso")
        else
            obiettivo("ob_tenuta")
        end
    else
        local P = Incontro.P_MONTAGNE
        obiettivo("ob_taxi")
        if base.lontano_da(p, P.x, P.y) <= ARRIVO then
            passo("gente", 0, "arrivato alla Paradise Taxi")
        end
    end
end

---------------------------------------------------------------- prova e consegna

local function altro_covo(p: string, perche: string, pausa: number)
    A.via_segno()
    if assegna(p) then
        passo("via", pausa, perche)
    else
        K.D.intro.rip, K.D.intro.ora = nil, nil
        passo("attesa", 0, perche .. ", nessun altro")
    end
end
local function attesa(I: any, p: string, dt: number)
    local R = A.R()
    if not K.in_tenuta() then
        R.nudo = true
    elseif R.nudo then -- si veste adesso per riprovare: una volta per attesa gli si dice che e' presto
        R.nudo = nil
        if not K.D.visti.richiama then
            K.D.visti.richiama = true
            K.salva()
            K.avviso(K.T("t_operazioni"), K.T("richiama"))
        end
    end
    if not (A.conta(I, dt, RIPROVA) or R.salta) then
        return
    end
    R.salta = nil
    local c = assegnato()
    if (not c or K.chiuso(c)) and not assegna(p) then
        R.aiuto = "f4_avanti" -- tornano da soli dopo qualche giorno; chi non vuole aspettare va avanti
        return
    end
    I.rip, I.ora = nil, nil
    K.ordine.nuovo()
    passo("via", 8, "si riprova")
end
local function fase_prova(I: any, p: string, dt: number)
    if K.D.inc.stato ~= "via" then
        attesa(I, p, dt)
        return
    end
    local R = A.R()
    local pausa = in_pausa(dt)
    local o = operazione()
    if o and not o.sparato and (o.fase == "andata" or o.fase == "pronti") and not K.in_tenuta() then
        R.senza = (R.senza or 0) + dt
        if R.senza >= 1.5 then -- una lettura sola potrebbe essere sbagliata
            R.senza, R.sparato, R.caduto = nil, nil, nil
            scrivi("tenuta tolta prima di sparare: l'assalto aspetta")
            K.posa()
            K.ordine.tolta()
        end
        return
    end
    R.senza = nil
    if o then
        if o.sparato and not R.sparato then
            R.fermo, R.aiuto = 0, nil
        end
        R.sparato = o.sparato
        if o.fase == "assalto" and (o.visti or 0) == 0 then -- modelli che non conosco: non finirebbe mai
            R.fermo = (R.fermo or 0) + dt
            if R.fermo >= CIECO and not R.aiuto then
                R.aiuto = "f4_avanti"
                scrivi("si spara ma non vedo la gang: Vai avanti in F4")
                K.intorno(o.covo)
            end
        elseif o.fase == "andata" or o.fase == "pronti" then -- si e' aperta da sola: chi e' li' e non riesce puo' ancora saltare
            fermo(dt, p, o.covo, 170)
        else
            R.fermo, R.aiuto = 0, nil
        end
        if o.fase == "pulito" or o.fase == "rientro" then
            R.sparato, R.caduto = nil, nil
            fase("consegna", "via", 8, "covo ripulito")
            K.manda("gui_consegna")
        elseif R.caduto then
            R.sparato, R.caduto = nil, nil
            K.termina()
            fallita("Jason a terra")
        elseif not pausa then
            obiettivo("ob_prova")
        end
        return
    end
    -- nessuna operazione: mai cominciata, oppure finita da poco
    local sparato = R.sparato
    R.sparato, R.caduto = nil, nil
    local c = assegnato()
    local come = if c then K.chiuso(c) else nil
    if not c then
        altro_covo(p, "covo sconosciuto", 8)
    elseif come == "vuoto" then
        K.manda("prova_vuoto")
        altro_covo(p, "covo vuoto", 16)
    elseif come or sparato then
        fallita(if come then "covo gia' ripulito, niente consegna" else "annullata durante l'assalto")
    elseif not K.ordine.passo(c, p, dt, pausa) and not pausa and K.in_tenuta() then
        fermo(dt, p, c, 170)
    end
end
local function fase_consegna(_I: any, p: string, dt: number)
    local o = operazione()
    if not o then
        fallita("operazione chiusa senza consegna")
    elseif o.consegnato and not K.occupato() then
        finita("prima consegna fatta", true)
    else
        fermo(dt, p, M.CENTRO, ARRIVO)
        if in_pausa(dt) then
            return
        end
        local R = A.R()
        if o.consegnato then
            return
        elseif o.fase == "rientro" then
            if R.mostrato ~= "taxi" then
                R.mostrato = "taxi"
                K.obiettivo("ob_consegna")
            end
        else
            obiettivo("ob_raccogli")
        end
    end
end

---------------------------------------------------------------- per assalto_intro e assalto.luau

function M.inizia(k: any, attrezzi: any)
    K, A, Incontro = k, attrezzi, attrezzi.Incontro
    base = Incontro.base
    chiedi, esiste, pos, dist = base.chiedi, base.esiste, base.pos, base.dist
    A.FASI.base, A.FASI.prova, A.FASI.consegna = fase_base, fase_prova, fase_consegna
    A.altro = M
end
-- anche quando le fasi sono ferme: Jason a terra, dopo il primo sparo, la prova e' fallita. Prima dell'assalto l'ordine resta aperto.
-- Se ne parla quando Jason e' di nuovo in piedi
function M.guarda(p: string)
    if K.D.intro.fase == "prova" and not A.R().caduto then
        local o = operazione()
        if o and o.sparato and o.fase ~= "pulito" and o.fase ~= "rientro" and chiedi("ENTITY::IS_ENTITY_DEAD", "h->b", p) == true
            and K.jason(p) == true then
            A.R().caduto = true
            scrivi("Jason a terra durante la prova")
        end
    end
end
-- missione, Lucia, script tolto: la battuta si interrompe. Al ritorno il dialogo ricomincia
function M.ferma()
    zitta()
end
-- "Vai avanti con l'introduzione"
function M.avanti()
    local f, stato = K.D.intro.fase, K.D.inc.stato
    if f == "base" and stato == "tenuta" then
        comincia_prova("saltato da F4")
    elseif f == "base" then
        A.via_segno()
        dopo_la_gente("saltato da F4")
    elseif f == "prova" and stato ~= "via" and assegnato() and not K.chiuso(assegnato()) then
        A.R().salta = true
    elseif f == "prova" then
        if operazione() then
            K.termina()
        end
        finita("saltato da F4", false)
    elseif f == "consegna" then -- il covo l'ha ripulito: l'operazione resta aperta e si paga lo stesso
        finita("consegna saltata da F4", true)
    end
end
-- covo ripulito con solo contanti, chiuso dall'app: vale come la prima consegna
function M.contanti()
    finita("prima operazione, solo contanti", true)
end
-- l'app e la voce di F4 mostrano un covo solo: quello assegnato
function M.covo(): any
    local f = K.D.intro.fase
    return if f == "consegna" or (f == "prova" and K.D.inc.stato == "via") then assegnato() else nil
end
function M.permette(c: any): boolean
    return K.D.intro.fase == "prova" and M.covo() == c and A.R().si == true
end

return M
