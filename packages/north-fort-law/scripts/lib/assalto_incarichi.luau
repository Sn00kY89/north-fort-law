-- Gli incarichi di Hargrove, finita l'introduzione (fase attivo): un covo alla volta, per messaggio. L'ordine non scade: silenzio finche' Jason
-- non si mette la tenuta, poi l'assalto comincia da solo (assalto_ordine.luau). Se l'aveva gia' addosso, solo a meno di 250 metri dal covo e non
-- in corsa, o quando se la rimette. Da Comandante c'e' anche l'elenco: li' l'ordine resta in cima, e parte
-- da solo soltanto vicino al covo, se no non lascerebbe scegliere altro. Chi usava gia' la mod (D.intro.vet = 1) ha l'elenco e basta.
-- Gira dentro assalto_intro.luau: due volte al secondo, solo con Jason libero, vivo e fuori dalle missioni.
-- D.inc.stato: domani (o riposo) = il prossimo la notte dopo la consegna, dalle 3, detta la paga (a mezzanotte); aspetta = tra 6 ore di gioco (contate in
--   D.intro.rip e ora), lo stesso covo se D.inc.covo c'e', se no un altro; offerto = ordine dato, D.inc.covo, finche' non e' consegnato.
--   D.inc.testo: ok = gli ha gia' detto buon lavoro; vuoto = quello prima era vuoto. D.inc.ultimi = gli ultimi covi, il piu' recente in fondo
-- D.prom = { g, gr, att }: g = D.giorni dell'ultima consegna; gr e att sono di assalto_promozioni.luau
--   fuori, avv e ult: vedi "fuori dalla contea" qui sotto
-- Fuori dalla contea di Vice-Dale (c.contea) Hargrove manda solo dopo la promozione al grado 2; prima nemmeno per ripiego, e
-- nemmeno nei covi scoperti dal giocatore, dove la contea non si sa. Il primo ordine da li' in poi e' fuori, con ord_fuori_1.
-- K = quello di assalto_prova piu': grado(), lista() (l'elenco e' aperto), paga_detta(),
-- in_coda(inizio), scarta(inizio), frase(gruppo) (un codice a caso), base = { x, y } (la Paradise Taxi)
local M: any = {}
local K: any = nil
local A: any = nil -- gli attrezzi di assalto_intro
local Prom: any = nil -- assalto_promozioni, o nil
local base: any = nil

M.seme = nil -- un numero: scelte sempre uguali, per le prove

local RIPROVA = 6 * 60 -- minuti di gioco dopo un no o un assalto andato male
local NOTTE = 3 -- tre ore dopo la paga di mezzanotte
local LEGGE = 8 -- secondi per leggere il messaggio prima che l'assalto cominci da solo
local VICINO = 400 -- metri: da Comandante l'ordine parte da solo solo qui
local BASE = 300 -- metri dalla Paradise Taxi: li' non si manda nessuno
local FINESTRA = 6 -- tra quanti covi si pesca
local AVVISO = 400 -- metri dal covo fuori contea: Hargrove ha fatto avvisare i vicini
-- il nome nei testi (ord_<nome>_1..n) e quanto e' dura: STIMA NOSTRA, vale come 1,5 km di strada a punto
local GANG: { [string]: any } = {
    ["Guardia Brothers"] = { id = "guardia", dura = 1, n = 3 }, ["Final Chapter"] = { id = "final", dura = 1.5, n = 3 },
    ["PTT Youngin"] = { id = "ptt", dura = 2, n = 3 }, ["San4San"] = { id = "san", dura = 2, n = 3 },
    ["Kingfishers"] = { id = "king", dura = 2.5, n = 3 }, ["Kolt & Associates"] = { id = "kolt", dura = 3, n = 3 },
    ["Polilla Negra"] = { id = "polilla", dura = 3.5, n = 3 }, ["M7"] = { id = "m7", dura = 4, n = 3 },
}
local CAMPO = { id = "campo", dura = 0, n = 4 } -- campi senza nome e covi scoperti

local Q: any = {} -- solo di questa sessione: { sparato, caduto, spari, nudo, pausa }

local function scrivi(t: string)
    K.log("incarichi: " .. t)
end
local function suoi(): boolean -- gli incarichi valgono per questa partita?
    return K ~= nil and K.D.intro.fase == "attivo" and K.D.intro.vet ~= 1
end
local function gang(c: any): any
    return GANG[c.gang or ""] or CAMPO
end
local function cerca(nome: string?): any
    for _, c in if nome then K.covi() else {} do
        if c.nome == nome then
            return c
        end
    end
    return nil
end

---------------------------------------------------------------- scelta

local caso: number? = nil
local function tira(n: number): number -- da 1 a n
    if not caso then
        local ok, t = pcall(function()
            return (vise :: any).time.clock()
        end)
        caso = (M.seme or math.floor((if ok and type(t) == "number" then t else 0) * 1000) + (A.adesso() or 0) * 7 + K.D.ops * 7919) % 2147483646 + 1
        for _ = 1, 3 do
            caso = (caso :: number) * 16807 % 2147483647
        end
    end
    caso = (caso :: number) * 16807 % 2147483647
    return (caso :: number) % n + 1
end
local function prima_fuori(): boolean -- e' ora del primo ordine fuori dalla contea?
    local P = K.D.prom
    return (P.gr or 0) >= 2 and not P.fuori
end
-- fatti tutti quelli che Hargrove puo' ordinare (Balsero e' troppo vicino alla Paradise Taxi: solo dall'elenco): il giro ricomincia, tenendo l'ultimo
local function rinnova(ultimo: any)
    local giro, B = K.D.giro, K.base
    for _, c in K.covi() do
        if c.contea and not giro[c.nome] and base.dist(B.x, B.y, c.x, c.y) >= BASE then
            return
        end
    end
    local tiene = ultimo ~= nil and giro[ultimo.nome] == true
    table.clear(giro) -- la stessa tabella: K.D si legge soltanto, una nuova messa qui non arriverebbe ai dati veri (assalto.luau, "dati")
    if tiene then
        giro[ultimo.nome] = true
    end
    scrivi("giro dei covi finito: si ricomincia")
end
-- prima quelli mai ripuliti in questo giro (D.giro, assalto_stato), anche se e' la stessa gang di fila; gli altri, e quelli scoperti dal giocatore, solo
-- se non ce ne sono. Poi quelli vicini e deboli, col grado quelli lontani e duri. Mai lo stesso covo ne' la stessa gang di fila, se ce ne sono altri
-- primo = solo tra i piu' facili fuori dalla contea
local function pesca(primo: boolean): any
    local ultimi, B = K.D.inc.ultimi, K.base
    local ultimo = cerca(ultimi[#ultimi])
    rinnova(ultimo)
    local buoni, stessa, stesso = {}, {}, {}
    local nuovi, nuovi_stessa = {}, {}
    local giro = K.D.giro
    for _, c in K.covi() do
        local d = base.dist(B.x, B.y, c.x, c.y)
        if primo and c.contea ~= "fuori" or (K.D.prom.gr or 0) < 2 and c.contea ~= "dentro" then
            continue
        end
        if (c.gang or c.tipo) and d >= BASE and not K.chiuso(c) then -- quelli segnati a mano no: non si sa che cosa c'e'
            local v = { covo = c, duro = d / 1000 + gang(c).dura * 1.5 }
            local uguale = ultimo and gang(c) == gang(ultimo)
            table.insert(if c == ultimo then stesso elseif uguale then stessa else buoni, v)
            if c ~= ultimo and c.contea and not giro[c.nome] then
                table.insert(if uguale then nuovi_stessa else nuovi, v)
            end
        end
    end
    local l = if #nuovi > 0 then nuovi elseif #nuovi_stessa > 0 then nuovi_stessa elseif #buoni > 0 then buoni elseif #stessa > 0 then stessa else stesso
    if #l == 0 then
        return nil
    end
    table.sort(l, function(a, b)
        return if a.duro ~= b.duro then a.duro < b.duro else a.covo.nome < b.covo.nome
    end)
    local quanti = math.min(#l, math.max(FINESTRA, #l // 4))
    local da = if primo then 0 else math.floor((#l - quanti) * (K.grado() - 1) / 4)
    return l[da + tira(quanti)].covo
end
function M.scegli(): any
    return (if prima_fuori() then pesca(true) else nil) or pesca(false)
end
-- il testo dell'ordine: mai quello usato l'ultima volta per la stessa gang
local function frase(c: any): string
    if c.contea == "fuori" and prima_fuori() then
        return "ord_fuori_1"
    end
    local G = gang(c)
    local inizio, prima = "ord_" .. G.id .. "_", 0
    for _, v in K.D.chat do
        if string.sub(v.id, 1, #inizio) == inizio then
            prima = tonumber(string.sub(v.id, #inizio + 1)) or 0
        end
    end
    local n = tira(if prima > 0 then G.n - 1 else G.n)
    return inizio .. (if prima > 0 and n >= prima then n + 1 else n)
end

---------------------------------------------------------------- passaggi

local function stato(s: string, covo: string?, perche: string)
    local c, I = K.D.inc, K.D.intro
    c.stato, c.covo, c.testo = s, covo, nil
    I.rip, I.ora = nil, nil
    Q = {}
    K.scarta("ctr_") -- l'avviso non ancora arrivato parlava dell'ordine di prima
    K.D.prom.avv = nil
    scrivi(s .. (if covo then ", " .. covo else "") .. ": " .. perche)
    K.salva()
end
local function domani(perche: string)
    K.D.prom.g = K.D.giorni
    stato("domani", nil, perche)
end
local function ricorda(nome: string)
    local u = K.D.inc.ultimi
    table.insert(u, nome)
    while #u > 3 do
        table.remove(u, 1)
    end
end
function M.dai(o: any, perche: string)
    K.ordine.nuovo()
    stato("offerto", o.covo.nome, perche)
    Q.pausa = LEGGE
    if K.in_tenuta() then
        K.ordine.addosso(o.covo)
    end
    local dato = K.manda(o.id, { covo = o.covo.nome }) ~= false
    if dato and o.id == "ord_fuori_1" then
        K.D.prom.fuori = 1
        K.salva()
    end
end
-- { covo, id } del prossimo, o nil se adesso sono tutti chiusi
function M.prossimo(): any
    local c = M.scegli()
    return if c then { covo = c, id = frase(c) } else nil
end
local function offri(perche: string): boolean
    local o = M.prossimo()
    if not o then
        domani("nessun covo aperto, si riprova domani")
        return false
    end
    M.dai(o, perche)
    return true
end
local function libero(): boolean -- si puo' dare un ordine? Un'operazione gia' consegnata non conta: la chiude quella dopo
    local o = K.op()
    return (o == nil or o.consegnato == true) and not K.D.prom.att and not (Prom and Prom.in_attesa())
end

-- Jason e' quasi al covo, in tenuta, e nessuno ha ancora sparato: Hargrove gli dice che i vicini sono avvisati. Una volta per ordine, mai con l'ordine
-- (chi legge i suoi piani avrebbe tempo) e mai due volte di fila la stessa frase. La prima e' ctr_3, la piu' chiara
local function avvisa(c: any, p: string)
    local P = K.D.prom
    if P.avv or c.contea ~= "fuori" or not K.in_tenuta() or K.ordine.sparato(c) or K.in_coda("ord_") then
        return
    end
    local x, y = base.pos(p)
    local d = if x then base.dist(x, y, c.x, c.y) else AVVISO
    if d >= AVVISO then
        return
    end
    local n = 3
    if P.ult then
        n = tira(3)
        n += if n >= P.ult then 1 else 0
    end
    if K.manda("ctr_" .. n) ~= false then
        P.avv, P.ult = 1, n
        scrivi(string.format("avviso ai vicini ctr_%d: %s, Jason a %.0f m", n, c.nome, d))
        K.salva()
    end
end
local function mia(c: any, o: any, p: string, dt: number)
    if (o.fase == "andata" or o.fase == "pronti") and not o.sparato then
        avvisa(c, p)
        Q.nudo = if K.in_tenuta() then 0 else (Q.nudo or 0) + dt
        if Q.nudo >= 1.5 then -- una lettura sola potrebbe essere sbagliata
            scrivi("tenuta tolta prima di sparare: l'assalto aspetta")
            Q = {}
            K.posa()
            K.ordine.tolta()
        end
        return
    end
    Q.sparato = o.sparato or Q.sparato
    K.scarta("ctr_") -- si e' gia' sparato: tardi per dirlo
    if o.consegnato then
        if not K.occupato() then
            K.ordine.chiudi()
            ricorda(c.nome)
            domani("consegnato")
        end
    elseif o.fase == "pulito" or o.fase == "rientro" then
        if K.D.inc.testo ~= "ok" then
            K.D.inc.testo = "ok"
            K.manda(if Q.spari then "ris_ok_2" else "ris_ok_1")
            K.salva()
        end
    elseif Q.caduto then
        K.termina()
        K.manda("ris_morto")
        stato("aspetta", c.nome, "Jason a terra")
    end
end
local function offerto(p: string, dt: number)
    local c = M.covo()
    if not c then
        if libero() then -- se no c'e' ancora la refurtiva di la' da consegnare
            offri("covo sconosciuto")
        end
        return
    end
    local o = K.op()
    if o and o.covo.nome == c.nome then
        mia(c, o, p, dt)
        return
    end
    local come, sparato = K.chiuso(c), Q.sparato
    Q.sparato, Q.caduto, Q.nudo = nil, nil, nil
    if come == "vuoto" then
        local ancora = K.D.inc.testo == "vuoto"
        K.manda(if ancora then "ris_vuoto_2" else "ris_vuoto_1")
        ricorda(c.nome)
        if offri("quello di prima era vuoto") then
            K.D.inc.testo = "vuoto"
            K.salva()
        end
    elseif come then
        K.ordine.chiudi()
        ricorda(c.nome)
        domani("ripulito, chiuso senza consegna")
    elseif sparato then
        K.manda("ris_fuga")
        stato("aspetta", c.nome, "annullata durante l'assalto")
    elseif not o or o.consegnato then
        if K.in_coda("ord_") then
            Q.pausa = LEGGE
            if K.in_tenuta() then -- se l'e' messa prima che il messaggio arrivasse
                K.ordine.addosso(c)
            end
        end
        avvisa(c, p)
        Q.pausa = (Q.pausa or LEGGE) - dt
        local x, y = base.pos(p)
        if x and (not K.lista() or base.dist(x, y, c.x, c.y) < VICINO) then
            K.ordine.passo(c, p, dt, Q.pausa > 0, K.lista() or K.D.rinuncia == c.nome)
        end
    end
end
local function aspetta(I: any, dt: number)
    if not A.conta(I, dt, RIPROVA) or not libero() then
        return
    end
    local c = cerca(K.D.inc.covo)
    if c and not K.chiuso(c) then
        M.dai({ covo = c, id = frase(c) }, "si riprova")
    else
        offri("un altro")
    end
end
local function giorno_dopo()
    local P = K.D.prom
    if P.g and K.D.giorni <= P.g or not libero() or not K.paga_detta() then
        return
    end
    local t = A.adesso()
    if t and t % 1440 // 60 >= NOTTE then
        offri("tre ore dopo la paga")
    end
end
local function attivo(I: any, p: string, dt: number)
    if Prom then
        Prom.passo(p, dt)
    end
    local s = K.D.inc.stato
    if s == "offerto" then
        offerto(p, dt)
    elseif s == "aspetta" then
        aspetta(I, dt)
    else
        giorno_dopo()
    end
    A.R().aiuto = nil -- "Vai avanti con l'introduzione" qui non c'entra
end

---------------------------------------------------------------- per assalto_intro e assalto.luau

function M.inizia(k: any, attrezzi: any, promozioni: any)
    K, A, Prom = k, attrezzi, promozioni
    base = A.Incontro.base
    A.FASI.attivo = attivo
    A.incarichi = M
    if Prom then
        Prom.inizia(K, A, M)
    end
end
-- a ogni giro, in tutte le fasi: chi arriva da una versione senza incarichi. I gradi che ha gia' non si festeggiano
function M.prepara()
    local D = K.D
    local P = D.prom
    if P.gr == nil then
        local f = D.fatti[D.inc.ultimi[#D.inc.ultimi] or ""]
        P.gr = K.grado()
        P.g = P.g or (f and f.g)
        K.salva()
    end
end
-- un'altra partita
function M.scorda()
    Q, caso = {}, nil
    if Prom then
        Prom.scorda()
    end
end
-- le fasi sono ferme (missione, Lucia, script tolto): la scena non c'e' piu'
function M.ferma()
    if Prom then
        Prom.ferma()
    end
end
-- anche a fasi ferme: Jason a terra dopo il primo sparo, l'assalto e' finito. Se ne parla quando e' di nuovo in piedi
function M.guarda(p: string)
    if not suoi() or K.D.inc.stato ~= "offerto" or Q.caduto then
        return
    end
    local o = K.op()
    if o and o.covo.nome == K.D.inc.covo and o.sparato and o.fase == "assalto" and K.jason(p) == true then
        Q.caduto = base.chiedi("ENTITY::IS_ENTITY_DEAD", "h->b", p) == true or nil
        Q.spari = Q.spari or base.chiedi("PED::IS_PED_SHOOTING", "h->b", p) == true or nil
    end
end
-- il covo ordinato, finche' non e' consegnato
function M.covo(): any
    return if suoi() and K.D.inc.stato == "offerto" then cerca(K.D.inc.covo) else nil
end
function M.richiama(): boolean -- si riprova lo stesso covo tra qualche ora
    return suoi() and K.D.inc.stato == "aspetta" and K.D.inc.covo ~= nil
end
function M.permette(c: any): boolean
    local mio = M.covo()
    return mio ~= nil and mio.nome == c.nome and A.R().si == true
end
-- covo ripulito con solo contanti, chiuso dall'app: vale come consegnato. true se domani arriva un altro ordine
function M.contanti(nome: string): boolean
    local c = M.covo()
    if not c or c.nome ~= nome then
        return false
    end
    K.ordine.chiudi()
    ricorda(nome)
    domani("ripulito, solo contanti")
    return K.grado() <= (K.D.prom.gr or 0) and not K.D.prom.att -- promosso: prima lo vuole incontrare
end
-- si puo' dire di no all'ordine? Con l'assalto aperto no: prima si annulla quello
function M.rifiutabile(): boolean
    local c, o = M.covo(), K.op()
    return c ~= nil and A.R().si == true and not (o and o.covo.nome == c.nome)
end
-- "Rifiuta l'incarico" nell'app, o "Trovane un altro" in WhatUp, gia' confermato
function M.rifiuta(): boolean
    if not M.rifiutabile() then
        return false
    end
    local c = M.covo()
    if K.in_coda("ord_fuori_1") then -- non l'ha mai letto: vale ancora
        K.D.prom.fuori = nil
    end
    K.scarta("ord_") -- se non e' ancora arrivato
    K.manda(K.frase("ris_no"))
    K.ordine.nuovo()
    ricorda(c.nome)
    stato("aspetta", nil, "rifiutato " .. c.nome)
    return true
end

return M
