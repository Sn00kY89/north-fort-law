--!strict
-- I messaggi di Hargrove: banner del telefono e suono, e la chat nell'app Paradise Taxi.
-- Si manda con M.manda(codice, { covo = ..., soldi = ... }?). Il messaggio aspetta in D.chat_coda (salvata nella partita: chiudendo il gioco non si
-- perde) finche' sei Jason, vivo, fuori dalle missioni; poi entra in D.chat e compare il banner. Uno alla volta.
-- I codici che cominciano con taxi_ sono della Paradise Taxi: banner senza suono, e nella chat resta solo l'ultimo.
-- I codici che cominciano con jason_ li scrive Jason: vanno nella chat senza banner.
-- Nei dati ci sono solo il codice, l'ora, il nome del covo e la cifra: il testo viene da assalto_testi, nella lingua di adesso.
local M = {}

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

local K: any = nil -- log, call, D, salva, morto, valido, testi, T, avviso, nome_covo, massimo
local pausa, calma, ritmo = 0, CALMA, 0
local era_jason, cieco = false, 0 -- ultima lettura riuscita, e da quanto non si legge

function M.inizia(k: any)
    K = k
end

-- caricata un'altra partita: D.chat e' quella nuova
function M.scorda()
    M.giro += 1
    pausa, calma, ritmo, era_jason, cieco = 0, CALMA, 0, false, 0
end

local function grezzo(id: string): string?
    local t = K.testi[K.D.lingua]
    if t and t.messaggi_grado and t.messaggi_grado[id] then -- gli incontri di promozione
        return t.messaggi_grado[id]
    end
    return (t and t.messaggi and t.messaggi[id]) or (K.testi.en and K.testi.en.messaggi and K.testi.en.messaggi[id]) or (K.testi.it and K.testi.it.messaggi and K.testi.it.messaggi[id])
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

-- true: preso in carico, arrivera'. false: codice sconosciuto, covo mancante o troppi in attesa
function M.manda(id: string, valori: any?): boolean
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
    table.insert(coda, { id = id, covo = covo, soldi = soldi })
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

local function banner(s: string, taxi: boolean): boolean
    local function b(t: string): buffer
        return buffer.fromstring(t .. "\0")
    end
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

-- nella chat, con l'ora di adesso
local function metti(v: any)
    local D = K.D
    local ore, minuti = numero("CLOCK::GET_CLOCK_HOURS"), numero("CLOCK::GET_CLOCK_MINUTES")
    table.insert(D.chat, { id = v.id, covo = v.covo, soldi = v.soldi, g = numero("CLOCK::GET_CLOCK_DAY_OF_MONTH"),
        m = if ore and minuti then ore * 60 + minuti else nil })
    while #D.chat > K.massimo do
        table.remove(D.chat, 1)
    end
    M.giro += 1
end
local function consegna()
    local D = K.D
    local v = table.remove(D.chat_coda, 1)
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
        K.log("messaggio di Jason: " .. v.id)
        return
    end
    local s = testo(v)
    local ok = banner(s, del_taxi(v.id))
    K.log("messaggio " .. v.id .. (if v.covo then " (" .. v.covo .. ")" else "") .. (if ok then "" else ": banner rifiutato"))
    if not ok then
        K.avviso(if del_taxi(v.id) then TAXI else K.T("chat_nome"), s)
    end
end

-- a ogni giro. libero = si legge che non c'e' una missione della storia
function M.passo(p: string, dt: number, libero: boolean)
    pausa = math.max(0, pausa - dt)
    if not libero then
        calma = CALMA
    end
    if #K.D.chat_coda == 0 then
        calma, era_jason = math.max(0, calma - dt), false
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
    local chi = jason(p)
    if chi ~= nil then
        era_jason, cieco = chi, 0
    else
        cieco += t
    end
    if not era_jason or cieco > 5 or K.morto(p) then
        calma = CALMA
        return
    end
    calma = math.max(0, calma - t)
    if calma <= 0 and pausa <= 0 then
        consegna()
    end
end

return M
