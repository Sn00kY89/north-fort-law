--!strict
-- I messaggi di Hargrove: nella sua chat di WhatUp, l'app dei messaggi del gioco, con l'avviso del telefono. Se VISE non lo permette restano
-- il banner e la chat nell'app Paradise Taxi.
-- Si manda con M.manda(codice, { covo = ..., soldi = ... }?). Il messaggio aspetta in D.chat_coda (salvata nella partita: chiudendo il gioco non si
-- perde) finche' sei Jason, vivo, fuori dalle missioni; poi entra in D.chat e compare il banner. Uno alla volta.
-- I codici che cominciano con taxi_ sono della Paradise Taxi: banner senza suono, in D.chat resta solo l'ultimo, e in WhatUp non vanno.
-- I codici che cominciano con jason_ li scrive Jason: vanno nella chat senza banner.
-- Nei dati ci sono solo il codice, l'ora, il nome del covo e la cifra: il testo viene da assalto_testi, nella lingua di adesso.
-- Le frasi che cambiano si pescano con M.scegli(gruppo), da assalto_frasi; quella mandata resta quella, perche' in D.chat c'e' il suo codice.
-- In WhatUp Jason puo' rispondere: le risposte le decide offerte(), ogni volta da capo, da D.chat e da come stanno le cose adesso. Non si salva niente.
local M = {}
local Frasi = require("@/assalto_frasi")

M.seme = nil :: number? -- scelte sempre uguali, per le prove
M.giro = 0 -- cambia quando la chat e' da rileggere

local CODA_MAX = 10 -- piu' di cosi' vuol dire che qualcuno manda a ogni giro
local BANNER_MS = 5000 -- la durata provata in gioco
local PAUSA, RISPOSTA = 7, 3 -- secondi tra un messaggio e il successivo, e dopo uno di Jason
local CALMA = 5 -- secondi dopo una missione, un caricamento, il ritorno a Jason
local SUONO = 0x175D347A
local LUOGO = "Port Vice City" -- uguale nelle due lingue
local TAXI = "Paradise Taxi" -- uguale nelle due lingue
local BANNER_BYTE = 255 -- di piu' VISE lo rifiuta
local CHI_JASON = 0x072B3FF4 -- player_jason
local CORPO_JASON = "0xFBF1DAE41545B75D" -- vise-validate: model-hash (player_story000_01)

local K: any = nil -- log, call, D, salva, morto, valido, testi, T, avviso, nome_covo, massimo, ordine() (covo ordinato e non cominciato, si puo' rifiutare), rifiuta(), mappa() (l'app ha la mappa),
-- squadra() = { covo, resta, occupata, attesa, volta } quando l'app mostra il suo pulsante, chiama(), finita() (consegnato e si puo' concludere), chiudi() (vero se chiusa)
local pausa, calma, ritmo = 0, CALMA, 0

function M.inizia(k: any)
    K = k
end

-- caricata un'altra partita: D.chat e' quella nuova
function M.scorda()
    M.giro += 1
    pausa, calma, ritmo = 0, CALMA, 0
    M.altra()
end

local function grezzo(id: string): string?
    local t = K.testi[K.D.lingua]
    if t and t.messaggi_grado and t.messaggi_grado[id] then -- gli incontri di promozione
        return t.messaggi_grado[id]
    end
    return (t and t.messaggi and t.messaggi[id]) or ((Frasi :: any)[K.D.lingua] or Frasi.en)[id] or (K.testi.en and K.testi.en.messaggi and K.testi.en.messaggi[id]) or (K.testi.it and K.testi.it.messaggi and K.testi.it.messaggi[id])
end

local function testo(v: any): string
    local t = string.gsub(grezzo(v.id) or "", "{(%a+)}", function(k: string): string?
        return if k == "covo" then K.nome_covo(v.covo or "", v.id) elseif k == "luogo" then (K.luogo and K.luogo(v.id)) or LUOGO elseif k == "soldi" then K.soldi(v.soldi or 0) else nil
    end)
    -- in ogni ordine Hargrove ricorda la squadra (chiesto dall'utente il 27/12)
    if string.sub(v.id, 1, 4) == "ord_" or v.id == "prova_ordine" then
        t ..= " " .. K.T("chiama_squadra")
    end
    return t
end

M.testo = testo -- { id, covo?, soldi? }

local caso: number? = nil
local function tira(n: number): number -- da 1 a n
    if not caso then
        local ok, t = pcall(function()
            return (vise :: any).time.clock()
        end)
        caso = (M.seme or math.floor((if ok and type(t) == "number" then t else 0) * 1000) + K.D.ops * 7919) % 2147483646 + 1
    end
    for _ = 1, 3 do
        caso = (caso :: number) * 16807 % 2147483647
    end
    return (caso :: number) % n + 1
end
local function codice(gruppo: string, i: number): string
    return if gruppo == "jason_consegna" and i == 1 then gruppo else gruppo .. "_" .. i
end
-- quelli che si possono usare adesso: mai l'ultimo di quel gruppo, e nemmeno il penultimo se sono almeno 5. Gli ultimi due stanno in D.prom.frasi
local function liberi(gruppo: string): { number }
    local n, u, l = Frasi.GRUPPI[gruppo], (K.D.prom.frasi or {})[gruppo] or {}, {}
    for i = 1, n do
        if gruppo == "ris_dove" and i == 1 and not K.mappa() then -- parla della mappa nell'app: c'e' solo con phone-kit
            continue
        end
        if n == 1 or (i ~= u[1] and (n < 5 or i ~= u[2])) then
            table.insert(l, i)
        end
    end
    return l
end
local function usato(gruppo: string, i: number)
    local P = K.D.prom
    P.frasi = P.frasi or {}
    P.frasi[gruppo] = { i, (P.frasi[gruppo] or {})[1] }
end
-- il codice di una frase a caso di quel gruppo; lo salva chi la manda
function M.scegli(gruppo: string): string
    local l = liberi(gruppo)
    local i = l[tira(#l)]
    usato(gruppo, i)
    return codice(gruppo, i)
end
-- consegna nell'Impaler: Jason scrive, Hargrove risponde. vale = la parte di Jason; seconda = un'altra borsa della stessa operazione;
-- muto = nel primo assalto risponde prova_ok
function M.consegna(vale: number?, seconda: boolean, muto: boolean)
    M.manda(M.scegli("jason_consegna"))
    if muto then
        return
    end
    local speciale = if seconda then "ris_altra" elseif vale and vale >= 5000 then "ris_ricca" elseif vale and vale < 500 then "ris_povera" else nil
    M.manda(M.scegli(if speciale and tira(2) == 1 then speciale else "ris_cons"))
end

-- true: preso in carico, arrivera'. false: codice sconosciuto, covo mancante o troppi in attesa
function M.manda(id: string, valori: any?, primo: boolean?): boolean -- primo = davanti agli altri: risponde a Jason
    if K == nil then
        return false
    end
    local covo, soldi = valori and valori.covo, valori and valori.soldi
    if type(covo) == "table" then
        covo = covo.nome
    end
    local t = grezzo(id)
    if t == nil or (type(covo) ~= "string" and string.find(t, "{covo}", 1, true))
        or (type(soldi) ~= "number" and string.find(t, "{soldi}", 1, true)) then
        K.log("messaggio " .. tostring(id) .. ": " .. (if t then "manca il covo o la cifra" else "non c'e' nei testi"))
        return false
    end
    local coda = K.D.chat_coda
    for _, v in coda do
        if v.id == id and v.covo == covo and v.soldi == soldi then
            return true -- gia' in attesa
        end
    end
    if #coda >= CODA_MAX then
        K.log("messaggio " .. id .. ": troppi in attesa")
        return false
    end
    table.insert(coda, if primo then 1 else #coda + 1, { id = id, covo = covo, soldi = soldi })
    K.salva()
    return true
end

-- quelli non ancora arrivati il cui codice comincia cosi'
function M.in_coda(inizio: string): boolean
    for _, v in K.D.chat_coda do
        if string.sub(v.id, 1, #inizio) == inizio then
            return true
        end
    end
    return false
end
function M.scarta(inizio: string)
    for i = #K.D.chat_coda, 1, -1 do
        if string.sub(K.D.chat_coda[i].id, 1, #inizio) == inizio then
            table.remove(K.D.chat_coda, i)
        end
    end
end

local function di_jason(id: string): boolean
    return string.sub(id, 1, 6) == "jason_"
end

local function del_taxi(id: string): boolean
    return string.sub(id, 1, 5) == "taxi_"
end

-- l'app c'e' da quando Hargrove ha scritto la prima volta, o da sempre per chi usava gia' la mod
function M.sbloccata(): boolean
    local i = K.D.intro
    return i.fase == "attivo" or i.vet == 1 or #K.D.chat > 0
end

-- chi scrive nella chat, nell'ordine della pagina: nome e vuota = chiavi dei testi, suo = i codici dei messaggi con lui. Per un altro basta
-- una riga qui e il suo inizio dei codici; i non letti nella partita (D.chat_nuovi) sono pero' un numero solo per tutti
local CONTATTI = {
    { id = "hargrove", nome = "chat_contatto", vuota = "chat_vuota", suo = function(id: string): boolean
        return not del_taxi(id) -- quelli della ditta stanno sulla copertina
    end },
}
local function contatto(chi: string?): any
    for _, c in CONTATTI do
        if c.id == chi then
            return c
        end
    end
    return CONTATTI[1]
end
-- per la pagina: dal piu' vecchio al piu' nuovo, { testo, ora ("" se non si sa), mio = l'ha scritto Jason, data = il giorno, se si sa, giorno = scritto solo se non e'
-- quello del messaggio prima }. v.g e' il giorno del mese, il gioco non ne da' altri: 31 e poi 1 e' un altro giorno, e lo stesso numero con
-- un'ora piu' indietro e' un altro mese. Un messaggio senza data non separa niente
function M.elenco(chi: string?): { any }
    local l, suo = {}, contatto(chi).suo
    local g, m
    for _, v in K.D.chat do
        if suo(v.id) then
            local nuovo = false
            if v.g then
                nuovo = g ~= nil and (v.g ~= g or (v.m ~= nil and m ~= nil and v.m < m))
                g, m = v.g, v.m or (if v.g == g then m else nil)
            end
            table.insert(l, { testo = testo(v), ora = if v.m then string.format("%02d:%02d", v.m // 60, v.m % 60) else "", mio = di_jason(v.id),
                data = if v.g then K.T("chat_giorno", v.g) else nil, giorno = if nuovo then K.T("chat_giorno", v.g) else nil })
        end
    end
    return l
end
-- quelli non letti, senza la ditta
function M.nuovi(chi: string?): number
    local n, chat, suo = 0, K.D.chat, contatto(chi).suo
    for i = math.max(1, #chat - K.D.chat_nuovi + 1), #chat do
        n += if suo(chat[i].id) then 1 else 0
    end
    return n
end
-- l'elenco della pagina: { id, nome, testo = l'ultimo messaggio, nuovi }
function M.contatti(): { any }
    local l = {}
    for _, c in CONTATTI do
        local ultimo = nil
        for i = #K.D.chat, 1, -1 do
            if c.suo(K.D.chat[i].id) then
                ultimo = testo(K.D.chat[i])
                break
            end
        end
        table.insert(l, { id = c.id, nome = K.T(c.nome), testo = ultimo or K.T(c.vuota), nuovi = M.nuovi(c.id) })
    end
    return l
end
-- le ultime buste annunciate da Hargrove, la piu' nuova in fondo: i soldi sono gia' scritti nei suoi messaggi, che stanno nella partita
function M.buste(quante: number): { number }
    local l = {}
    for i = #K.D.chat, 1, -1 do
        local v = K.D.chat[i]
        if #l < quante and string.sub(v.id, 1, 9) == "ris_paga_" and type(v.soldi) == "number" then
            table.insert(l, 1, v.soldi)
        end
    end
    return l
end

-- l'ultimo bonifico della ditta: i soldi sono gia' sul conto anche se il messaggio aspetta ancora
function M.bonifico(): number?
    for _, l in { K.D.chat_coda, K.D.chat } do
        for i = #l, 1, -1 do
            if del_taxi(l[i].id) and type(l[i].soldi) == "number" then
                return l[i].soldi
            end
        end
    end
    return nil
end

function M.letti()
    if K.D.chat_nuovi > 0 then
        K.D.chat_nuovi = 0
        K.salva()
    end
end

local function numero(nome: string): number?
    local ok, n = K.call(nome, "->i32")
    return if ok and type(n) == "number" then n else nil
end

-- nil se non si legge
local function jason(p: string): boolean?
    local ok, pc = K.call("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX", "h->h", p)
    if ok and K.valido(pc) then
        local okn, n = K.call("PERSCHAR::_GET_PERSCHAR_INFO_HASH", "h->i32", pc)
        if okn and type(n) == "number" and n ~= 0 then
            return n % 4294967296 == CHI_JASON
        end
    end
    local okm, m = K.call("ENTITY::GET_ENTITY_MODEL", "h->u64", p)
    local corpo = if okm and m ~= nil then string.upper((string.gsub(tostring(m), "^0[xX]", ""))) else ""
    if not string.find(corpo, "[1-9A-F]") then
        return nil
    end
    return "0x" .. corpo == CORPO_JASON
end

M.jason = jason

-- mai a meta' di una lettera accentata
local function corto(s: string): string
    if #s <= BANNER_BYTE then
        return s
    end
    local n = BANNER_BYTE - 3
    while n > 0 and bit32.band(string.byte(s, n + 1), 0xC0) == 0x80 do
        n -= 1
    end
    return string.sub(s, 1, n) .. "..."
end

local function b(t: string): buffer
    return buffer.fromstring(t .. "\0")
end
local function banner(s: string, taxi: boolean): boolean
    local ok, id = K.call("VISE::_PHONE_NOTIFY", "u32,buf,buf,buf,u32,u64,u32->u32", vise.joaat("unita_assalto_hargrove"),
        b(K.T("chat_sotto")), b(if taxi then TAXI else K.T("chat_nome")), b(corto(s)), 0, 0, BANNER_MS)
    if ok and type(id) == "number" and id > 0 then
        if not taxi then
            K.call("VISE::_PHONE_PLAY_SOUND", "u32->b", SUONO)
        end
        return true
    end
    return false
end

---------------------------------------------------------------- WhatUp

-- Il contatto e la chat li tiene VISE, non il salvataggio (mai la funzione del gioco che scrive li' i messaggi: restano per sempre): qui si rifanno da D.chat. Dal sorgente di VISE 1.2.1:
--   una chat mostra 16 fumetti; dal diciassettesimo VISE ripete il testo nuovo anche in quello prima: piena, si toglie e si rimette;
--   i posti per le chat sono 16 per tutte le mod, e quello di una chat tolta torna libero solo quando si apre WhatUp;
--   togliere il contatto non toglie la chat: vanno tolti tutti e due;
--   l'avviso col segno 1 suona da solo, e freccia su apre la chat del suo contatto;
--   un messaggio in arrivo accende il pallino sulla riga della chat, anche quando si rimette una chat gia' letta: non c'e' modo di evitarlo.
--   una risposta scelta la da' _SMS_POLL_REPLY con -3, col suo numero da 0, e VISE non scrive niente nella chat: il messaggio di Jason lo mettiamo noi.
local PIENA, RIFATTA = 16, 10 -- rimettendola si lascia posto per i prossimi: un messaggio di Jason e la risposta, tre volte
local FUMETTO = 255 -- byte
local RIFATTE_MAX = 3 -- chat tolte senza che si sia mai aperta la sua: poi basta fino al riavvio, i posti servono anche alle altre mod
local PROVE = 20 -- due al secondo, prima di dire che il contatto non si puo' mettere
local BUIO = 2 -- secondi senza leggere chi gioca, con lo stesso corpo: poi si toglie tutto

local W = { va = nil :: boolean?, prove = 0, t = 0, cieco = 0, calma = 3, rifatte = 0, basta = false, detto = false,
    id = nil :: number?, messo = false, sporco = false, -- il contatto, se c'e' adesso, e se la chat e' ancora da togliere
    nome = "", foto = nil :: any, corpo = "", mandati = {} :: { string }, stato = "", tagliata = false,
    attesa = "", -- lo stato per cui la chat aspetta che si apra il telefono
    offerte = {} :: { any }, scritte = "", muta = 0, muta_detta = false, -- le risposte che si vedono adesso; se VISE le rifiuta, fino a quando non si riprova
    ora = 0, fermo = 0, -- secondi contati qui; quanto manca perche' l'avviso sparisca: fino ad allora freccia su deve trovare la chat
    fisse = {} :: { [string]: string }, solo = false, -- la frase scelta per un gruppo finche' non la usa; "Faccio da solo", fino a telefono riposto
    qui = 0, invitato = nil :: string?, -- secondi vicino al covo; quello per cui Hargrove ha gia' offerto la squadra
    sicuro_da = 0, sicuro = nil :: string? } -- il covo per cui ha toccato "Trovane un altro": manca la conferma

local function telefono(): any
    local g = (vise :: any).gameui
    local f = if type(g) == "table" then g.phone else nil
    return if type(f) == "table" and type(f.contact_add) == "function" and type(f.contact_remove) == "function" then f else nil
end
local function telefono_aperto(): boolean
    local f = telefono()
    local ok, si = pcall(function()
        return f.is_open()
    end)
    return ok and si == true
end

-- true: i messaggi stanno in WhatUp, e nell'app non c'e' la chat
function M.whatup(): boolean
    return W.va == true or (W.va == nil and telefono() ~= nil)
end

-- in pezzi che stanno in un fumetto: alla fine di una frase, se no di una parola, mai a meta' di una lettera accentata
local function spezza(s: string): { string }
    s = string.gsub(string.gsub(s, "%c", " "), "^%s+", "")
    local l = {}
    while #s > FUMETTO do
        local frase, parola
        for i = FUMETTO + 1, 2, -1 do
            if string.byte(s, i) == 32 then
                parola = parola or i - 1
                if i <= FUMETTO // 3 then
                    break
                elseif string.find(string.sub(s, i - 1, i - 1), "[%.!?]") then
                    frase = i - 1
                    break
                end
            end
        end
        local n = frase or parola
        if not n then
            n = FUMETTO
            while n > 1 and bit32.band(string.byte(s, n + 1), 0xC0) == 0x80 do
                n -= 1
            end
        end
        table.insert(l, (string.gsub(string.sub(s, 1, n), "%s+$", "")))
        s = string.gsub(string.sub(s, n + 1), "^%s+", "")
    end
    if s ~= "" then
        table.insert(l, s)
    end
    return l
end
M.spezza = spezza

-- i fumetti degli ultimi messaggi interi, dal piu' vecchio: { chiave, testo, mio, primo = comincia un messaggio }. true: sono tutti
local function fumetti(): ({ any }, boolean)
    local l, chat = {}, K.D.chat
    for i = #chat, 1, -1 do
        local v = chat[i]
        if not del_taxi(v.id) and grezzo(v.id) then
            if #l > PIENA * 2 then
                return l, false
            end
            local pezzi = spezza(testo(v))
            for k = #pezzi, 1, -1 do
                table.insert(l, 1, { chiave = table.concat({ v.id, tostring(v.g), tostring(v.m), k, pezzi[k] }, "|"), testo = pezzi[k],
                    mio = di_jason(v.id), primo = k == 1 })
            end
        end
    end
    return l, true
end

-- via contatto e chat: con Lucia, in una partita dove non ha ancora scritto, scaricando lo script. Si puo' chiamare sempre; se VISE non
-- lo fa, si riprova
local function svuota(): boolean
    if W.sporco and K.call("VISE::_SMS_CLEAR_THREAD", "u32->b", W.id) then
        W.sporco, W.mandati, W.stato = false, {}, ""
        W.offerte, W.scritte, W.sicuro = {}, "", nil
        W.rifatte += 1
    end
    return not W.sporco
end
local function togli(): boolean
    if W.id == nil then
        return true
    end
    svuota()
    if W.messo then
        local ok, via, perche = pcall(function()
            return telefono().contact_remove(W.id)
        end)
        W.messo = not (ok and (via == true or perche == "not_found"))
    end
    if W.sporco or W.messo then
        return false
    end
    W.id, W.nome, W.stato, W.attesa = nil, "", "", ""
    return true
end
M.via = togli

local function rinuncia(perche: string)
    W.va = false
    togli()
    if not W.detto then
        W.detto = true
        K.log("WhatUp non si puo' usare (" .. perche .. "): i messaggi restano nell'app Paradise Taxi")
    end
end

-- il contatto, col nome nella lingua di adesso. false: non ancora, o rinunciato (W.va)
local function contatto_messo(): boolean
    local f, nome = telefono(), K.T("chat_contatto")
    if W.messo and W.nome == nome then
        return true
    end
    if f == nil then
        rinuncia("VISE non ha la funzione")
        return false
    end
    if W.foto == nil then
        local ok, k = pcall((vise :: any).gameui.picture_load, "@/assets/hargrove.png", "assalto_hargrove")
        W.foto = if ok and type(k) == "string" then k else false
    end
    local function metti_contatto(foto: any): (boolean, any, any)
        return pcall(f.contact_add, nome, nil, foto, nil, false, if W.messo then W.id else nil)
    end
    local ok, id, perche = metti_contatto(W.foto or nil)
    if W.foto and not (ok and type(id) == "number") then -- forse e' la foto
        ok, id, perche = metti_contatto(nil)
    end
    if ok and type(id) == "number" and id > 0 then
        W.id, W.messo, W.nome, W.prove = id, true, nome, 0
        return true
    end
    W.prove += 1
    if W.prove >= PROVE or perche == "not_supported" then
        W.prove = 0
        rinuncia("contatto: " .. tostring(if ok then perche else id))
    end
    return false
end

-- WhatUp mostra D.chat. true: e' a posto. Senza avvisi ne' suoni. Si chiama solo quando si e' appena letto che gioca Jason.
-- Il contatto si mette subito; la chat, che occupa un posto, solo quando serve: col telefono aperto, o adesso = c'e' un messaggio nuovo.
-- Cosi' passare da Jason a Lucia e tornare non consuma niente
local function allinea(adesso: boolean): boolean
    local stato = K.D.lingua .. M.giro
    if W.messo and W.stato == stato then
        return true
    end
    adesso = adesso or telefono_aperto()
    if not adesso and W.messo and W.attesa == stato then
        return true
    end
    local l, tutti = fumetti()
    if #l == 0 then
        return togli()
    end
    if (W.id and not W.messo) and not togli() then -- tolto a meta'
        return false
    end
    -- quanti ce ne sono di nuovi: quelli gia' mandati sono un pezzo di l, che comincia dal primo, o di piu' non ce ne stavano
    local da: number? = nil
    for fine = #l, #W.mandati, -1 do
        local prima = fine - #W.mandati
        if #W.mandati == 0 or not ((prima == 0 and tutti) or W.tagliata) then
            continue
        end
        local uguali = true
        for i, chiave in W.mandati do
            if l[prima + i].chiave ~= chiave then
                uguali = false
                break
            end
        end
        if uguali then
            da = fine + 1
            break
        end
    end
    local rifai = #W.mandati > 0 and (da == nil or #W.mandati + #l - da + 1 > PIENA)
    if rifai then
        if telefono_aperto() or W.fermo > 0 then -- la chat sullo schermo resterebbe quella vecchia: appena lo riponi. O c'e' ancora l'avviso
            return false
        end
        if not svuota() then
            rinuncia("la chat non si toglie")
            return false
        end
    end
    if W.rifatte >= RIFATTE_MAX and #W.mandati == 0 then
        W.basta = true
        rinuncia("rimessa troppe volte senza aprirla")
        return false
    end
    if not contatto_messo() then
        return false
    end
    if #W.mandati == 0 and not adesso then
        W.va, W.attesa = true, stato
        return true
    end
    if #W.mandati == 0 then
        local primo = if #l > PIENA - 4 then #l - RIFATTA + 1 else 1
        while primo < #l and not l[primo].primo do -- mai da meta' di un messaggio
            primo += 1
        end
        da, W.tagliata = primo, primo > 1 or not tutti
    end
    local quanti = #W.mandati
    for i = da :: number, #l do
        local ok, n = K.call("VISE::_SMS_SEND", "u32,buf,i32,u32->u32", W.id, b(l[i].testo), if l[i].mio then 1 else 0, 0)
        W.sporco = true
        if not ok or type(n) ~= "number" or n <= 0 then
            rinuncia("messaggio: " .. tostring(n))
            return false
        end
        table.insert(W.mandati, l[i].chiave)
    end
    if quanti == 0 then
        K.log("WhatUp: chat di Hargrove, " .. #W.mandati .. " messaggi")
    end
    W.va, W.stato = true, stato
    return true
end

-- il messaggio nuovo puo' andare in WhatUp adesso? nil: si aspetta; false: si fa come prima
local function pronto(v: any): boolean?
    if W.va == false then
        return false
    end
    if W.va == nil and not contatto_messo() then
        return if W.va == false then false else nil
    end
    if telefono_aperto() and W.messo and #W.mandati > 0
        and (W.stato ~= K.D.lingua .. M.giro or #W.mandati + #spezza(testo(v)) > PIENA) then
        return nil -- c'e' da rifare la chat: a telefono chiuso
    end
    return true
end

---------------------------------------------------------------- la consegna

-- il piu' vecchio si toglie, ma non gli ultimi sei della paga: la pagina del grado fa il disegno con quelli
local function accorcia()
    local chat = K.D.chat
    while #chat > K.massimo do
        local paghe, via = 0, 1
        for i = #chat, 1, -1 do
            if string.sub(chat[i].id, 1, 9) == "ris_paga_" and paghe < 6 then
                paghe += 1
            else
                via = i
            end
        end
        table.remove(chat, via)
    end
end
-- nella chat, con l'ora di adesso
local function metti(v: any)
    local D = K.D
    local ore, minuti = numero("CLOCK::GET_CLOCK_HOURS"), numero("CLOCK::GET_CLOCK_MINUTES")
    table.insert(D.chat, { id = v.id, covo = v.covo, soldi = v.soldi, g = numero("CLOCK::GET_CLOCK_DAY_OF_MONTH"),
        m = if ore and minuti then ore * 60 + minuti else nil })
    accorcia()
    M.giro += 1
end
---------------------------------------------------------------- le risposte di Jason

-- [tipo] = le risposte: id di Jason, poi = gruppo o codice di Hargrove. resta = si puo' ridare; ancora = le altre restano
local DOPO: { [string]: { any } } = {
    primo = { { id = "jason_primo_1", poi = "ris_primo_1" }, { id = "jason_primo_2", poi = "ris_primo_2" }, { id = "jason_primo_3", poi = "ris_primo_3" } },
    ok = { { id = "jason_ok_1", poi = "ris_bene_1" }, { id = "jason_ok_2", poi = "ris_bene_2" }, { id = "jason_ok_3", poi = "ris_bene_3" } },
    vuoto = { { id = "jason_vuoto_1", poi = "ris_giro_1" }, { id = "jason_vuoto_2", poi = "ris_giro_2" } },
    male = { { id = "jason_male_1", poi = "ris_male_1" }, { id = "jason_male_2", poi = "ris_male_2" } },
    paga = { { id = "jason_paga_1", poi = "ris_soldi", ancora = true }, { id = "jason_paga_2", poi = "ris_passo" }, { id = "jason_paga_3", poi = "ris_cassa_1" } },
}
local TIPI: { [string]: string } = { msg_primo = "primo", prova_ordine = "ordine", ris_ok_1 = "ok", ris_ok_2 = "ok", ris_vuoto_1 = "vuoto", ris_vuoto_2 = "vuoto",
    ris_morto = "male", ris_fuga = "male", ris_paga_1 = "paga", ris_paga_2 = "paga", ris_paga_3 = "paga" }
-- le chiacchiere: dopo, il messaggio di prima e' ancora l'ultimo
local function chiacchiera(id: string): boolean
    return di_jason(id) or del_taxi(id) or string.find(id, "^ris_si_") ~= nil or string.find(id, "^ris_dove_") ~= nil or string.find(id, "^ris_soldi_") ~= nil
        or string.find(id, "^ris_passo_") ~= nil or id == "ris_cassa_1" or string.find(id, "^ris_arrivo_") ~= nil or string.find(id, "^ris_sq_") ~= nil
        or string.find(id, "^ris_fine_") ~= nil or id == "ris_solo" or id == "ris_altri" or id == "ris_ultimi" or id == "ris_minuto" or id == "ris_torno"
end
-- una a caso di quel gruppo, sempre la stessa finche' non la usa
local function fissa(gruppo: string): string
    if not W.fisse[gruppo] then
        local l = liberi(gruppo)
        W.fisse[gruppo] = codice(gruppo, l[tira(#l)])
    end
    return W.fisse[gruppo]
end
local OTTO = 8 -- di piu' VISE le rifiuta tutte
local PRIMA = { "squadra", "fine", "ordine", "paga", "primo", "male", "vuoto", "ok" } -- in quest'ordine: se sono troppe cadono le ultime
-- le risposte che hanno senso adesso, sull'ultimo messaggio di ogni tipo: { id, poi, covo?, resta?, fai? }. Le decide da capo ogni volta
local function offerte(libero: boolean): { any }
    local D, l = K.D, {}
    if not libero or #D.chat_coda > 0 then -- sta per scrivere lui, o Jason ha appena risposto
        return l
    end
    local di: { [string]: { any } } = {}
    local visti: { [string]: boolean }, date, altro = {}, {}, nil -- altro = il messaggio suo piu' nuovo, che non e' una chiacchiera
    local covo, si_rifiuta = K.ordine()
    local sicuro = W.sicuro
    local S = K.squadra()
    local invito, torna = false, nil :: boolean? -- Hargrove ha offerto la squadra e lui non ha risposto; "torno a prendere il resto" dopo l'ultima borsa
    for i = #D.chat, 1, -1 do
        local v = D.chat[i]
        if di_jason(v.id) then
            date[v.id] = true
            local tipo = string.match(v.id, "^jason_(%a+)_%d+$")
            if tipo and v.id ~= "jason_paga_1" then
                date[tipo] = true
            end
        end
        if string.find(v.id, "^ris_arrivo_") and S and v.covo == S.covo and not date.sq and not date.jason_solo then
            invito = true
        end
        if torna == nil and (v.id == "jason_torno" or string.find(v.id, "^jason_consegna")) then
            torna = v.id == "jason_torno"
        end
        local tipo = if string.sub(v.id, 1, 4) == "ord_" then "ordine" else TIPI[v.id]
        if tipo and not visti[tipo] then
            visti[tipo] = true
            local l = {}
            di[tipo] = l
            if tipo == "ordine" then
                if covo and v.covo == covo then
                    if sicuro == covo and si_rifiuta then -- un tocco solo non basta, come nell'app
                        return { { id = "jason_resto", covo = covo, fai = "resta" }, { id = "jason_sicuro", covo = covo, fai = "rifiuta" } }
                    end
                    if not date.si then
                        local q = liberi("jason_si") -- sempre le stesse due per lo stesso ordine
                        local n = (v.g or 0) * 1440 + (v.m or 0)
                        table.insert(l, { id = codice("jason_si", q[n % #q + 1]), poi = "ris_si", covo = covo, due = codice("jason_si", q[(n + 1) % #q + 1]) })
                    end
                    if si_rifiuta then
                        table.insert(l, { id = "jason_no", covo = covo, fai = "chiede" })
                    end
                    table.insert(l, { id = "jason_dove", poi = "ris_dove", covo = covo })
                end
            elseif not date[tipo] and (if tipo == "primo" then D.intro.fase == "contatto"
                elseif tipo == "paga" then D.busta > 0 and D.busta_da ~= 1
                elseif tipo == "vuoto" then altro == nil or altro == "ordine" and covo ~= nil
                else altro == nil) then
                for _, q in DOPO[tipo] do
                    if not date[q.id] then
                        table.insert(l, q)
                    end
                end
            end
        end
        if altro == nil and not chiacchiera(v.id) then
            altro = tipo or "altro"
        end
    end
    if S and S.resta > 0 and not S.occupata and not W.solo then
        di.squadra = { { id = fissa("jason_sq"), covo = S.covo, fai = "squadra" } }
        if invito then
            table.insert(di.squadra, { id = "jason_solo", covo = S.covo, poi = "ris_solo" })
        end
    end
    if not torna and K.finita() then
        di.fine = { { id = fissa("jason_fine"), fai = "fine" }, { id = "jason_torno", poi = "ris_torno" } }
    end
    for _, tipo in PRIMA do
        for _, q in di[tipo] or {} do
            if #l < OTTO then
                table.insert(l, q)
            end
        end
    end
    local o = l[1]
    if o and o.due and #l <= (if si_rifiuta then 3 else 2) then -- da solo: due conferme
        table.insert(l, 2, { id = o.due, poi = "ris_si", covo = o.covo })
    end
    return l
end
local function togli_risposte()
    W.offerte, W.scritte = {}, ""
    K.call("VISE::_SMS_SET_REPLIES", "u32,buf->i32", W.id, b(""))
end
-- le mette nel telefono, se sono cambiate
local function offri(libero: boolean)
    if not W.messo or #W.mandati == 0 or W.ora < W.muta then
        return
    end
    if W.sicuro and not telefono_aperto() then
        W.sicuro = nil
    end
    W.solo = W.solo and telefono_aperto()
    local l = if #W.mandati <= PIENA - 2 then offerte(libero) else {} -- ci devono stare lui e Hargrove
    local t = {}
    for i, o in l do
        t[i] = testo(o)
    end
    local scritte = table.concat(t, "\n")
    if scritte == W.scritte then
        W.offerte = l
        return
    end
    if W.scritte ~= "" then -- con lo stesso numero di risposte VISE non ridisegna: prima si tolgono
        togli_risposte()
    end
    if #l > 0 then
        local ok, n = K.call("VISE::_SMS_SET_REPLIES", "u32,buf->i32", W.id, b(scritte))
        if not ok or n ~= #l then
            W.muta = W.ora + 30
            togli_risposte()
            if not W.muta_detta then
                W.muta_detta = true
                K.log("WhatUp: risposte rifiutate (" .. tostring(n) .. "), riprovo ogni 30 secondi")
            end
            return
        end
    end
    W.offerte, W.scritte = l, scritte
end
-- ha scelto: vale solo se e' ancora tra quelle giuste, perche' intanto l'ordine puo' essere cambiato (dall'app, o partito)
local function rispondi(o: any, libero: boolean)
    local D, buona = K.D, false
    for _, q in offerte(libero) do
        buona = buona or (q.id == o.id and q.covo == o.covo)
    end
    if not buona then
        K.log("risposta " .. o.id .. ": non vale piu'")
        return
    end
    if o.fai == "rifiuta" and W.ora - W.sicuro_da < 1 then -- appena comparsa: e' ancora il tocco di prima
        return
    end
    W.sicuro = nil
    if o.fai == "chiede" then
        W.sicuro, W.sicuro_da = o.covo, W.ora
        return
    elseif o.fai == "resta" then
        return
    end
    local id, poi = o.id, o.poi
    if o.fai == "squadra" then -- la stessa strada del pulsante dell'app: parte adesso, la risposta di Hargrove dopo
        local S = K.squadra()
        if S.attesa > 0 then
            poi = "ris_minuto"
        else
            K.chiama()
            local dopo = K.squadra()
            if not dopo or dopo.resta >= S.resta then
                K.log("risposta " .. id .. ": la squadra non si puo' chiamare")
                return
            end
            poi = if S.volta == 1 then "ris_sq" elseif S.volta == 2 then "ris_altri" else "ris_ultimi"
        end
    elseif o.fai == "fine" then -- come la X dell'app; se no dice lui perche'
        if not K.chiudi() then
            return
        end
        poi = "ris_fine"
    end
    W.solo = id == "jason_solo" or W.solo
    if o.fai == "rifiuta" then -- la stessa strada del tasto dell'app: di la' parte anche la risposta di Hargrove
        if not K.rifiuta() then
            K.log("risposta " .. o.id .. ": l'ordine non si puo' piu' rifiutare")
            return
        end
        id = "jason_no"
    else
        local gruppo, n = string.match(id, "^(jason_%a+)_(%d+)$")
        if gruppo and Frasi.GRUPPI[gruppo] then
            usato(gruppo, tonumber(n) :: number)
            W.fisse[gruppo] = nil
        end
        M.manda(if Frasi.GRUPPI[poi] then M.scegli(poi) else poi, { covo = o.covo, soldi = D.busta }, true)
    end
    metti({ id = id }) -- subito, la risposta di Hargrove e' in coda
    pausa = RISPOSTA
    K.salva()
    K.log("risposta di Jason: " .. id)
end
local function ascolta(libero: boolean)
    if #W.offerte == 0 then
        return
    end
    local ok, n = K.call("VISE::_SMS_POLL_REPLY", "u32,i32->i32,u32", W.id, -3)
    if ok and type(n) == "number" and n >= 0 then
        W.rifatte = 0 -- per rispondere ha aperto la chat
        M.letti()
        local o = W.offerte[n + 1]
        togli_risposte() -- subito: un secondo tocco non trova niente
        if o then
            rispondi(o, libero)
        end
    end
end

-- vicino al covo Hargrove offre la squadra, una volta. covo = quello dell'operazione, o nil; vale = l'app la offre, non l'ha ancora chiamata e non si spara;
-- piano() = non ci sta passando di corsa
local RESTA = 4 -- secondi li' vicino
function M.arrivo(covo: string?, vale: boolean, piano: () -> boolean, dt: number)
    if not vale or W.va ~= true then -- detto tardi non serve piu'
        if M.in_coda("ris_arrivo_") then
            M.scarta("ris_arrivo_")
        end
        W.qui, W.invitato = 0, if covo then W.invitato else nil
        return
    elseif W.invitato == covo then
        return
    end
    W.qui += dt
    if W.qui < RESTA or not piano() then
        W.qui = math.min(W.qui, RESTA) -- appena rallenta
        return
    end
    W.invitato = covo
    for i = #K.D.chat, 1, -1 do -- gia' detto prima di una ricarica, e da allora ha parlato solo della squadra
        local v = K.D.chat[i]
        if string.find(v.id, "^ris_arrivo_") then
            if v.covo == covo then
                return
            end
            break
        elseif not (v.id == "ris_solo" or di_jason(v.id) or string.find(v.id, "^ris_sq_") or v.id == "ris_altri" or v.id == "ris_ultimi" or v.id == "ris_minuto") then
            break
        end
    end
    M.manda(M.scegli("ris_arrivo"), { covo = covo })
end

-- contatto e chat solo con Jason: con Lucia, o se non si sa chi gioca, non c'e' niente
local function whatup_passo(p: string, dt: number, libero: boolean)
    W.t += dt
    if W.t < (if W.messo and #W.mandati == 0 or #W.offerte > 0 then 0.2 else 0.5) then -- la chat deve esserci prima che si arrivi a WhatUp, e chi risponde non aspetta
        return
    end
    local t = W.t
    W.t = 0
    W.ora += t
    W.fermo = math.max(0, W.fermo - t)
    if W.va == false and W.id == nil then
        return
    end
    local chi = jason(p)
    W.cieco = if chi == nil then W.cieco + t else 0
    if chi == nil and p == W.corpo and W.cieco <= BUIO then -- una lettura mancata: si guarda ancora
        return
    elseif not chi then
        W.calma, W.corpo = 3, ""
        if W.id then
            local c_era = W.messo
            if togli() and c_era then
                K.log("WhatUp: contatto di Hargrove tolto")
            end
        end
        return
    end
    W.corpo = p
    if W.va == false then -- rinunciato senza riuscire a togliere tutto
        togli()
        return
    end
    if W.messo and #W.mandati > 0 then
        local ok, aperta = K.call("VISE::_SMS_POLL_REPLY", "u32,i32->i32,u32", W.id, -2)
        if ok and aperta == 1 then -- ha aperto la sua chat: letti, e VISE ha liberato i posti
            W.rifatte = 0
            M.letti()
        end
        ascolta(libero)
    else -- tornato adesso
        W.calma = math.max(0, W.calma - t)
        if W.calma > 0 then
            return
        end
    end
    allinea(false)
    -- letta e quasi piena: a telefono chiuso si rifa', se no non ci sarebbe posto per rispondere
    if #W.mandati > PIENA - 2 and W.rifatte == 0 and W.fermo <= 0 and not telefono_aperto() and #offerte(libero) > 0 then
        svuota()
    end
    offri(libero)
end

local function consegna()
    local D = K.D
    local v = D.chat_coda[1]
    local su_whatup = false
    if not del_taxi(v.id) and grezzo(v.id) then
        local si = pronto(v)
        if si == nil then
            pausa = 1
            return
        end
        su_whatup = si
    end
    table.remove(D.chat_coda, 1)
    if grezzo(v.id) == nil then -- salvato da un'altra versione
        K.log("messaggio " .. tostring(v.id) .. ": non c'e' piu' nei testi")
        K.salva()
        return
    end
    if del_taxi(v.id) then -- uno al giorno: se no in un mese i messaggi di Hargrove sparirebbero
        for i = #D.chat, 1, -1 do
            if del_taxi(D.chat[i].id) then
                if i > #D.chat - D.chat_nuovi then
                    D.chat_nuovi -= 1
                end
                table.remove(D.chat, i)
            end
        end
    end
    metti(v)
    local suo = di_jason(v.id)
    if not suo or D.chat_nuovi > 0 then -- i nuovi sono gli ultimi: il suo in mezzo conta
        D.chat_nuovi = math.min(D.chat_nuovi + 1, #D.chat)
    end
    K.salva() -- prima del banner: qualunque cosa succeda, nella chat c'e'
    pausa = if suo then RISPOSTA else PAUSA
    if suo then
        if su_whatup then
            allinea(true)
        end
        K.log("messaggio di Jason: " .. v.id)
        return
    end
    local s = testo(v)
    W.fermo = 0 -- l'avviso di prima lascia il posto a questo
    if su_whatup and W.rifatte == 0 and #W.mandati + #spezza(s) > PIENA - 2 and not telefono_aperto() then
        svuota() -- il posto per rispondere si fa adesso: dopo, freccia su non troverebbe piu' la chat
    end
    if su_whatup and allinea(true) then
        local function avvisa(foto: any): boolean
            local ok, id = K.call("VISE::_PHONE_NOTIFY", "u32,buf,buf,buf,u32,u64,u32->u32", W.id, b(W.nome), b(W.nome), b(corto(s)), 1, foto, BANNER_MS)
            return ok and type(id) == "number" and id > 0
        end
        local ok = avvisa(W.foto or 0) or (W.foto and avvisa(0))
        W.fermo = if ok then BANNER_MS / 1000 + 1 else 0
        K.log("messaggio " .. v.id .. (if v.covo then " (" .. v.covo .. ")" else "") .. " su WhatUp" .. (if ok then "" else ": avviso rifiutato"))
        if not ok then
            K.avviso(W.nome, s)
        end
        return
    end
    local ok = banner(s, del_taxi(v.id))
    K.log("messaggio " .. v.id .. (if v.covo then " (" .. v.covo .. ")" else "") .. (if ok then "" else ": banner rifiutato"))
    if not ok then
        K.avviso(if del_taxi(v.id) then TAXI else K.T("chat_nome"), s)
    end
end

-- caricata un'altra partita: se si era rinunciato a WhatUp si riprova. Contatto e chat restano a VISE, allinea() li confronta con la partita nuova
function M.altra()
    if W.va == false and not W.basta then
        W.va, W.prove = nil, 0
    end
end

-- a ogni giro. libero = si legge che non c'e' una missione della storia
function M.passo(p: string, dt: number, libero: boolean)
    whatup_passo(p, dt, libero)
    pausa = math.max(0, pausa - dt)
    if not libero then
        calma = CALMA
    end
    if #K.D.chat_coda == 0 then
        calma = math.max(0, calma - dt)
        return
    end
    ritmo += dt
    if ritmo < 0.5 then
        return
    end
    local t = ritmo
    ritmo = 0
    if not libero then
        return
    end
    if jason(p) ~= true or K.morto(p) then -- si legge adesso che e' Jason: una lettura di prima non vale, puo' essere gia' Lucia
        calma = CALMA
        return
    end
    calma = math.max(0, calma - t)
    if calma <= 0 and pausa <= 0 then
        consegna()
    end
end

return M
