-- L'incontro da Comandante: Hargrove appoggiato al muso della sua Stanier, girato come l'auto, con la birra che gli da' in mano la posa del gioco; per terra,
-- alla sua destra, una cassa da sei. Jason ha 15 secondi per prenderne una: gliela mette in mano il gioco, coi suoi comandi BEVI e LASCIA (provato il 27/12).
-- Di ripiego le bottiglie aperte a terra, ai due lati della cassa: quella di Hargrove se il gioco non tiene quella posa, quella di Jason se non gliela da'.
-- Qui ci sono gli oggetti, i punti calcolati dall'auto, il pulsante e la richiesta al gioco; scena e battute sono in assalto_incontro.luau e assalto_promozioni.luau.
-- Se un oggetto non arriva la scena va avanti lo stesso: senza cassa non c'e' niente da prendere, e il dialogo e' quello di chi non la prende.
-- K = log, T, Cassone (cerca, togli); base = le letture di assalto_incontro.luau
local M: any = {}
local Nativi = require("assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'
local K: any, base: any, Prompt: any = nil, nil, nil

-- metri e gradi.
--   muso: in mezzo al davanti dell'auto. "avanti" si conta dalla punta del muso, letta dalle misure del modello: STIMATO, da vedere in gioco
--   parafango: anteriore destro. La posa e' quella provata in gioco il 23 e 24/12, la cassa e' stimata; "avanti" si conta dal centro
--   lato = a destra dell'auto. La cassa e' alla destra di Hargrove, fuori dall'auto e dalle sue gambe: DA VEDERE in gioco
--   bottiglia: quella di Hargrove, contata dal centro della cassa, verso di lui; quella di Jason e' dalla parte opposta
--   su, per cassa e bottiglia: quanto sopra il terreno; 0 = appoggiata
local POSTI = {
    muso = { posa = { muso = true, avanti = 0.08, lato = 0, su = 0.35, gira = 0 }, cassa = { muso = true, avanti = 0.2, lato = 0.65, su = 0, gira = 0 },
        bottiglia = { avanti = 0, lato = -0.23, su = 0, gira = 0 } },
    parafango = { posa = { avanti = 1.48, lato = 1.05, su = 0.35, gira = -126.5 }, cassa = { avanti = 0.55, lato = 1.35, su = 0, gira = 90 },
        bottiglia = { avanti = 0.22, lato = -0.07, su = 0, gira = 0 } },
} :: { [string]: any }
M.DOVE = "muso"
M.MUSO = 2.65 -- metri dal centro alla punta, se le misure del modello non si leggono: stimati
M.VALORI = {
    posa = POSTI.muso.posa,
    cassa = POSTI.muso.cassa,
    bottiglia = POSTI.muso.bottiglia,
}
M.ASSI = { "avanti", "lato", "su", "gira" }
-- i nomi sono in objects.txt di Kerosene; il numero e' MurmurHash3 del nome, come dice quel file (con la busta torna)
local CASSA = "0x669133015EE23D27" -- vise-validate: model-hash (prop_am_beer_piswasser_pack_01a)
local BOTTIGLIA = "0xA4313971413B29CE" -- vise-validate: model-hash (prop_am_beer_piswasser_bottle_01a_open)
local RIPIDO = math.cos(math.rad(20)) -- terreno piu' inclinato di cosi': li' non ci si appoggia niente
local GRADINO = 0.3 -- metri: se il terreno letto differisce di piu' da quello sotto Hargrove, si usa il suo
local PULSANTE = 0.8 -- metri dal terreno
local ASPETTA, CORRE, TARDI = 10, 40, 60 -- secondi per arrivare; per poterla chiedere (Jason corre, o e' appena arrivato); secondi in cui si cerca ancora per toglierlo

local C: any = nil -- la scena: { auto, x, y, z, a = { x, y, z } in radianti, terra = quota sotto Hargrove, cose = { cassa, lui, io } }
local via: { string } = {} -- da togliere
local libere: { [string]: any } = {} -- da togliere, ma Jason potrebbe averle prese: { t }
local USO = 60 -- secondi: quanto si aspetta che Jason ne lasci una; poi passa al gioco
local tardi: { any } = {} -- chiesti e mai arrivati: se arrivano dopo si tolgono
local prompt: number? = nil
local preso, ritmo, giro_t = false, 0, 0
local specchio = 1 -- -1 = la cassa alla sinistra di Hargrove (M.ingombro)

local function scrivi(t: string)
    K.log("brindisi: " .. t)
end
-- dal punto { lato, avanti, su } dell'auto al mondo; a = inclinazione, rollio, direzione (ordine 2 del gioco)
local function mondo(q: any, a: any, lato: number, avanti: number, su: number): (number, number, number)
    local x, y, z = lato * math.cos(a.y) + su * math.sin(a.y), avanti, -lato * math.sin(a.y) + su * math.cos(a.y)
    y, z = y * math.cos(a.x) - z * math.sin(a.x), y * math.sin(a.x) + z * math.cos(a.x)
    return q.x + x * math.cos(a.z) - y * math.sin(a.z), q.y + x * math.sin(a.z) + y * math.cos(a.z), q.z + z
end
local function punto(q: any, a: any, v: any): any
    local x, y, z = mondo(q, a, v.lato, v.avanti + (if v.muso then M.MUSO else 0), v.su)
    return { x = x, y = y, z = z, dir = a.z + math.rad(v.gira) }
end
local function dove(auto: string): (any, any)
    local x, y, z = base.pos(auto)
    local ok, rx, ry, rz = base.call("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", auto, 2)
    if not x or not ok or type(rx) ~= "number" or type(ry) ~= "number" or type(rz) ~= "number" then
        return nil, nil
    end
    return { x = x, y = y, z = z }, { x = rx, y = ry, z = rz }
end
local min, max = buffer.create(32), buffer.create(32)
local misurata = false
local function dimensioni(modello: any): boolean -- in min e max; azzerati, se no resterebbero le misure di prima
    buffer.fill(min, 0, 0)
    buffer.fill(max, 0, 0)
    return (base.call("MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", modello, min, max))
end
local function misura(auto: string)
    if misurata then
        return
    end
    misurata = true
    local ok = dimensioni(base.modello(auto))
    local y = if ok then buffer.readf32(max, 4) else 0
    local buona = y >= 2.2 and y <= 3.2 -- una berlina
    M.MUSO = if buona then y else M.MUSO
    scrivi(string.format("muso a %.2f m dal centro%s", M.MUSO, if buona then "" else string.format(", stimati (letto %.2f)", y)))
end
-- dove sta Hargrove, da un'auto scelta sulla carta (in piano) o da quella vera
function M.appoggio(q: any): any
    return punto(q, { x = 0, y = 0, z = q.dir }, M.VALORI.posa)
end
function M.appoggio_vero(auto: string): any
    misura(auto)
    local q, a = dove(auto)
    return if q then punto(q, a, M.VALORI.posa) else nil
end
-- al contrario: dove va l'auto perche' Hargrove stia in quel punto, girato cosi'
function M.auto_per(H: any, z: number): any
    local dir = H.dir - math.rad(M.VALORI.posa.gira)
    local x, y = mondo({ x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = dir }, M.VALORI.posa.lato,
        M.VALORI.posa.avanti + (if M.VALORI.posa.muso then M.MUSO else 0), 0)
    return { x = H.x - x, y = H.y - y, z = z, dir = dir }
end

---------------------------------------------------------------- oggetti

local function calma(h: string) -- come la busta: niente urti, niente peso, per il gioco non c'e' niente da raccogliere
    base.call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
    base.call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, false, false, false)
    base.call("ENTITY::SET_ENTITY_HAS_GRAVITY", "h,b->", h, false)
    base.call("ENTITY::_SET_ENTITY_FULLY_LOOTED", "h,b->", h, true)
end
local suolo, normale = buffer.create(16), buffer.create(16)
-- il terreno in quel punto, cercato da z in giu': quota e normale (nil = in piano, o non letta)
local function terreno(x: number, y: number, z: number): (number?, any)
    local ok, si = base.call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "v3,buf,buf->b", x, y, z, suolo, normale)
    if not ok or si ~= true then
        return nil, nil
    end
    local n = { x = buffer.readf32(normale, 0), y = buffer.readf32(normale, 4), z = buffer.readf32(normale, 8) }
    return buffer.readf32(suolo, 0), if n.z > 0 and n.z <= 1.01 then n else nil
end
local bassi: { [string]: number } = {} -- [modello] = quanto sta sotto l'origine il punto piu' basso (0 = l'origine e' la base)
local function basso(modello: string): number?
    if not bassi[modello] then
        local ok = dimensioni(modello)
        local a, b = buffer.readf32(min, 8), buffer.readf32(max, 8)
        if ok and b - a > 0.05 and b - a < 0.6 and a > -0.6 and a < 0.3 then
            bassi[modello] = a
            scrivi(string.format("%s: alta %.2f m, base a %.2f dall'origine", if modello == CASSA then "cassa" else "bottiglia", b - a, a))
        end
    end
    return bassi[modello]
end
-- dove va un oggetto: appoggiato al terreno di quel punto. nil = troppo ripido
local function a_terra(chi: string, modello: string): any
    local c, b = M.VALORI.cassa, M.VALORI.bottiglia
    local verso = if chi == "cassa" then 0 elseif chi == "lui" then 1 else -1
    local q = punto(C, C.a, { muso = c.muso, avanti = c.avanti + verso * b.avanti, lato = specchio * (c.lato + verso * b.lato), su = 0,
        gira = if chi == "cassa" then c.gira else b.gira })
    local z, n = terreno(q.x, q.y, C.terra + 1.5)
    if not z or math.abs(z - C.terra) > GRADINO then
        scrivi(string.format("%s: terreno %s, uso quello di Hargrove, %.2f", chi, if z then string.format("a %.2f", z) else "non letto", C.terra))
        z, n = C.terra, nil
    elseif n and n.z < RIPIDO then
        scrivi(string.format("%s: terreno inclinato di %.0f gradi, non la metto", chi, math.deg(math.acos(math.min(n.z, 1)))))
        return nil
    end
    q.terra, q.stimata = z, basso(modello) == nil
    q.z = z + (if chi == "cassa" then c.su else b.su) - (basso(modello) or 0)
    -- segue la pendenza: la normale vista dall'oggetto
    local s, co = math.sin(q.dir), math.cos(q.dir)
    q.rx = if n then math.atan2(n.x * s - n.y * co, n.z) else 0
    q.ry = if n then math.atan2(n.x * co + n.y * s, n.z) else 0
    return q
end
-- creato gia' al suo punto e mai spostato: la busta, spostata, in gioco cadeva
local function posa(o: any, nome: string)
    calma(o.h)
    base.call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", o.h, true)
    local x, y, z = base.pos(o.h)
    if not x then
        scrivi(nome .. ": non leggo dov'e'")
    elseif base.dist(x, y, o.x, o.y) > 0.02 or math.abs(z - o.z) > 0.02 then
        scrivi(string.format("%s: ferma a %.2f m dal suo punto, %.2f in altezza", nome, base.dist(x, y, o.x, o.y), z - o.z))
    end
    base.call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", o.h, o.rx, o.ry, o.dir, 2, true) -- radianti
end
local function togli(o: any)
    if not o then
        return
    end
    if o.h then
        table.insert(via, o.h)
    elseif o.chiesto then
        o.t = 0
        table.insert(tardi, o)
    end
    o.stato, o.chiesto = "tolta", nil
end
local function nostro(h: string, o: any): boolean -- e' gia' un altro dei nostri?
    if table.find(via, h) then
        return true
    end
    for _, c in if C then C.cose else {} do
        if c ~= o and c.h == h then
            return true
        end
    end
    return false
end
local function trova(o: any, subito: boolean?): (string?, boolean)
    local h, guardato = K.Cassone.cerca(o, o.modello, 0.3, subito) -- le due bottiglie stanno a 46 cm
    if h and (nostro(h, o) or base.chiedi("ENTITY::IS_ENTITY_ATTACHED", "h->b", h) == true) then -- una che qualcuno tiene in mano non si adotta
        h = nil
    end
    return h, guardato
end
local function nuovo(chi: string, modello: string): any
    local o = a_terra(chi, modello) or { x = C.x, y = C.y, z = C.terra, stato = "no" }
    o.chi, o.modello, o.stato, o.t = chi, modello, o.stato or "da_chiedere", 0
    return o
end
-- La ricerca di un oggetto va fatta con Jason quasi fermo (assalto_cassone.luau). Finche' e' lontano si crea senza cercare prima: cosi' arrivando c'e' gia', e
-- si ritrova e si ferma quando rallenta (o.cieca)
local LONTANO, RICERCHE = 60, 3 -- metri; ricerche a vuoto prima di chiederne un'altra
local function lontano(o: any): boolean
    local p = base.me()
    local d = if p then base.lontano_da(p, o.x, o.y) else math.huge
    return d > LONTANO and d < math.huge
end
-- la stessa, chiesta prima in quel punto e mai ritrovata: si aspetta quella
local function gia_chiesta(o: any): boolean
    for i, t in tardi do
        if t.modello == o.modello and base.dist(t.x, t.y, o.x, o.y) < 0.3 then
            table.remove(tardi, i)
            return true
        end
    end
    return false
end
-- una richiesta alla volta
local function oggetti_passo(dt: number)
    for _, nome in { "cassa", "lui", "io" } do
        local o = C.cose[nome]
        if not o or o.stato == "no" or o.stato == "tolta" then
            continue
        elseif o.stato == "pronta" then
            if not base.esiste(o.h) then
                scrivi(nome .. ": sparita da sola")
                o.stato, o.h = "no", nil
            end
            continue
        end
        local h, guardato = trova(o) -- arrivata adesso, o rimasta da un caricamento
        o.t += if not o.cieca then dt elseif guardato then ASPETTA / RICERCHE + 0.1 else 0
        if h then
            o.h, o.chiesto = h, nil
            local b = if o.stimata then basso(o.modello) else nil
            if b and math.abs(b) > 0.01 then -- le misure si leggono solo adesso, col modello caricato: se ne fa un'altra all'altezza giusta
                togli(o)
                C.cose[nome] = nuovo(nome, o.modello)
                return
            end
            posa(o, nome)
            o.stato = "pronta"
            scrivi(string.format("%s a terra: quota %.2f, terreno %.2f%s", if nome == "cassa" then "cassa" elseif nome == "lui" then "bottiglia di Hargrove" else "bottiglia di Jason",
                o.z, o.terra, if o.stimata then ", misure non lette" else ""))
        elseif o.stato == "da_chiedere" and (guardato or lontano(o)) and gia_chiesta(o) then
            o.stato, o.t, o.chiesto, o.cieca = "chiesta", 0, true, true
        elseif o.stato == "da_chiedere" and (guardato or lontano(o)) then
            o.cieca = not guardato
            if o.cieca then
                scrivi(nome .. ": chiesta da lontano")
            end
            if K.annuncia then
                K.annuncia("brindisi", "VISE::_CREATE_OBJECT")
            end
            local ok, si = base.call("VISE::_CREATE_OBJECT", "u64,v3,b->i32", o.modello, o.x, o.y, o.z, false)
            o.stato, o.t, o.chiesto = "chiesta", 0, true
            if not ok or si ~= 1 then
                scrivi(nome .. ": oggetto rifiutato")
                o.stato, o.chiesto = "no", nil
            end
        elseif o.t > ASPETTA and o.cieca then -- Jason e' li' e non c'e': se ne chiede un'altra
            scrivi(nome .. ": da lontano non e' arrivata, la chiedo di nuovo")
            o.stato, o.t, o.chiesto, o.cieca = "da_chiedere", 0, nil, nil
        elseif o.t > (if o.stato == "da_chiedere" then CORRE else ASPETTA) then
            scrivi(nome .. ": non arriva")
            togli(o)
            o.stato = "no"
        end
        return
    end
end

-- Jason la tiene, o e' attaccata a qualcosa? Quello che non si legge vale come un si'
local function in_uso(h: string): boolean
    local p = base.me()
    return not p or base.chiedi("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", h, p) ~= false or base.chiedi("ENTITY::IS_ENTITY_ATTACHED", "h->b", h) ~= false
end
-- toglie un oggetto. In uso non si cancella mai: si aspetta, e se non finisce, o se lo script se ne va, passa al gioco. true = non e' piu' nostro
local function leva(h: string, subito: boolean): boolean
    local l = libere[h]
    if l and in_uso(h) then
        l.t += 0.5
        if not subito and l.t < USO then
            return false
        end
        scrivi("Jason la sta usando, o non si legge: la lascio al gioco")
        base.call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(h))
        libere[h] = nil
        return true
    end
    K.Cassone.togli(h)
    return false
end

---------------------------------------------------------------- mezzi fermi accanto al posto

-- il loro rettangolo comprende il braccio e le forche, che stanno in alto o sono sottili: dal centro a 4 m dal centro della Stanier in poi non occupano il posto.
-- Vale solo dove un mezzo accanto e' ammesso (accanto = true in assalto_promozioni.luau)
local SOLLEVATORI = {
    ["0xE335F1738A073FEB"] = true, -- vise-validate: model-hash (telehandler)
    ["0x1E24E10BAA8F013A"] = true, -- vise-validate: model-hash (forklift)
}
local LARGO = 4
-- piu' largo di cosi' non e' un mezzo da strada ma un aereo: le ali stanno in alto e non occupano il posto, la fusoliera si'
local ALI, FUSOLIERA = 5, 1.5 -- metri: larghezza; meta' larghezza che conta
-- rettangolo di un modello, dall'alto: { x1, x2, y1, y2 } attorno all'origine. nil = non si legge
local function pianta(modello: any): any
    if not dimensioni(modello) then
        return nil
    end
    local r = { buffer.readf32(min, 0), buffer.readf32(max, 0), buffer.readf32(min, 4), buffer.readf32(max, 4) }
    local l, a = r[2] - r[1], r[4] - r[3]
    if l >= ALI and l < 30 and a > 0.5 and a < 30 then
        local x = (r[1] + r[2]) / 2
        return { x - FUSOLIERA, x + FUSOLIERA, r[3], r[4], largo = l }
    end
    return if l > 0.3 and l < ALI and a > 0.5 and a < 30 then r else nil
end
-- i due rettangoli si toccano? r nel sistema dell'auto, s girato di g e spostato in (x, y)
local function tocca(r: any, s: any, x: number, y: number, g: number): boolean
    local co, si = math.cos(g), math.sin(g)
    local function fuori(a: any, b: any, dx: number, dy: number, c: number, n: number): boolean -- gli angoli di b, visti da a, stanno tutti da una parte?
        local x1, x2, y1, y2 = math.huge, -math.huge, math.huge, -math.huge
        for i = 1, 2 do
            for j = 3, 4 do
                local px, py = dx + b[i] * c - b[j] * n, dy + b[i] * n + b[j] * c
                x1, x2, y1, y2 = math.min(x1, px), math.max(x2, px), math.min(y1, py), math.max(y2, py)
            end
        end
        return x2 < a[1] or x1 > a[2] or y2 < a[3] or y1 > a[4]
    end
    return not fuori(r, s, x, y, co, si) and not fuori(s, r, -x * co - y * si, x * si - y * co, co, -si)
end
-- q = il posto dell'auto { x, y, dir }, modello = il suo; mezzi = { { h, d, modello } }, vuoti e fermi. Torna che cosa occupa il posto (nil = libero) e quello che si e'
-- visto, per il log. Sceglie anche da che lato va la cassa: a destra, o a sinistra se a destra c'e' un mezzo
function M.ingombro(q: any, modello: string, mezzi: { any }): (string?, string)
    specchio = 1
    local p, c = M.VALORI.posa, M.VALORI.cassa
    local auto = pianta(modello)
    if not auto or auto[4] < 2.2 or auto[4] > 3.2 or auto[2] < 0.7 or auto[2] > 1.4 then
        auto = { -1, 1, -M.MUSO, M.MUSO }
    end
    local muso, visti = auto[4], {}
    local grande = { auto[1] - 0.1, auto[2] + 0.1, auto[3] - 0.1, muso + 0.1 }
    local function quadro(lato: number, avanti: number, m: number): any
        return { lato - m, lato + m, avanti - m, avanti + m }
    end
    local posa = quadro(p.lato, p.avanti + (if p.muso then muso else 0), 0.4)
    local avanti = c.avanti + (if c.muso then muso else 0)
    local destra, sinistra = quadro(c.lato, avanti, 0.3), quadro(-c.lato, avanti, 0.3)
    local no: string?, a_destra, a_sinistra = nil, false, false
    for _, m in mezzi do
        local s, zona = pianta(m.modello), "niente"
        local x, y = base.pos(m.h)
        local dir = base.numero("ENTITY::GET_ENTITY_HEADING", "h->f32", m.h)
        if not s or not x or not dir then
            zona = if m.d < 4 then "misure non lette, troppo vicino" else "misure non lette, lontano abbastanza"
            no = no or (if m.d < 4 then zona else nil)
        else
            local dx, dy, co, si = x - q.x, y - q.y, math.cos(q.dir), math.sin(q.dir)
            local lx, ly, g = dx * co + dy * si, dy * co - dx * si, dir - q.dir
            local d, sx = tocca(destra, s, lx, ly, g), tocca(sinistra, s, lx, ly, g)
            if tocca(grande, s, lx, ly, g) then
                zona = "l'auto"
            elseif tocca(posa, s, lx, ly, g) then
                zona = "Hargrove"
            elseif d or sx then
                zona = if d and sx then "la cassa, da tutti e due i lati" elseif d then "la cassa a destra" else "la cassa a sinistra"
            end
            if zona == "l'auto" or zona == "Hargrove" then
                if SOLLEVATORI[m.modello] and math.sqrt(dx * dx + dy * dy) >= LARGO then
                    zona ..= ", ma e' un sollevatore abbastanza lontano: non conta"
                else
                    no = no or zona
                end
            end
            a_destra, a_sinistra = a_destra or d, a_sinistra or sx
            zona = string.format("%s; misure %.1f x %.1f, a destra %.1f, avanti %.1f, girato di %.0f", zona, s.largo or (s[2] - s[1]), s[4] - s[3], lx, ly, math.deg(g))
        end
        table.insert(visti, string.format("modello %s a %.1f m tocca: %s", m.modello, m.d, zona))
    end
    if a_destra and a_sinistra then
        no = no or "la cassa"
    elseif a_destra then
        specchio = -1
    end
    return no, table.concat(visti, " | ")
end
function M.a_destra() -- senza mezzi da guardare: la cassa dove sta di solito
    specchio = 1
end

---------------------------------------------------------------- la birra in mano, coi comandi del gioco

-- Provato in gioco il 27/12 su Jason: l'oggetto si legge solo con "true"; stato 65D42F41 = la tiene, B28E0759 = beve. La lascia lui, quando vuole:
-- da qui non gliela si toglie mai
local BIRRE = { 0xF6267653, 0x367DE062 } -- Pilsner; se il gioco non la da', Patriot
local MODO = 0x65D42F41
local LIBERO, IN_MANO = 1.5, 3 -- secondi per avere le mani vuote; secondi per averla in mano dopo averla chiesta
local mano: any = nil -- la richiesta di adesso: { t, chiesta }

local function leggi(nome: string, firma: string, ...): any -- nil = non si sa
    local ok, r = Nativi.severa(nome, firma, ...)
    return if ok then r else nil
end
local function esa(v: any): string
    return if type(v) == "number" then string.format("%08X", v) else tostring(v)
end
M.leggi = leggi
-- quello che una persona ha in mano coi comandi del gioco: 0 = niente
local function oggetti_in_mano(p: string): (any, any)
    return leggi("TASK::GET_ITEM_INTERACTION_ITEM_ID", "h,b->u32", p, false), leggi("TASK::GET_ITEM_INTERACTION_ITEM_ID", "h,b->u32", p, true)
end
-- ha in mano una delle nostre birre?
function M.tiene(p: string): boolean
    local a, b = oggetti_in_mano(p)
    return table.find(BIRRE, a) ~= nil or table.find(BIRRE, b) ~= nil
end
-- mani vuote, a piedi, niente in corso: solo se si legge tutto
local function libero(p: string): boolean
    local a, b = oggetti_in_mano(p)
    return a == 0 and b == 0 and leggi("TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION", "h,b->b", p, false) == false
        and leggi("TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION", "h,b->b", p, true) == false
        and leggi("TASK::_IS_WORLD_ITEM_INTERACTION_ACTIVE", "h->b", p) == false and base.chiedi("WEAPON::IS_PED_ARMED", "h,i32->b", p, 6) == false
        and base.chiedi("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false) == false
end
local function richiesta(item: number): buffer
    local b = buffer.create(128)
    buffer.writeu32(b, 0, item)
    buffer.writeu32(b, 4, MODO)
    buffer.writeu8(b, 0x3E, 1)
    return b
end
-- una sola richiesta al gioco. true = accettata
function M.avvia(p: string): boolean
    for _, item in BIRRE do
        if leggi("TASK::CAN_START_ITEM_INTERACTION", "h,buf->b", p, richiesta(item)) == true then
            local si = leggi("TASK::_START_ITEM_INTERACTION", "h,buf->b", p, richiesta(item))
            scrivi(string.format("birra in mano: chiesta %s, risposta %s", esa(item), tostring(si)))
            return si == true
        end
    end
    scrivi("birra in mano: il gioco non la da'")
    return false
end
-- per il log: oggetto, stato, in corso
function M.come_sta(p: string): string
    local a, b = oggetti_in_mano(p)
    return string.format("oggetto %s/%s, stato %s, in corso %s/%s", esa(a), esa(b), esa(leggi("TASK::GET_ITEM_INTERACTION_STATE", "h->u32", p)),
        tostring(leggi("TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION", "h,b->b", p, false)), tostring(leggi("TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION", "h,b->b", p, true)))
end

---------------------------------------------------------------- per assalto_incontro.luau

local function via_prompt()
    if prompt then
        pcall(Prompt.remove, prompt)
        prompt = nil
    end
end
-- l'auto e' al suo posto e Hargrove c'e'
function M.comincia(auto: string)
    M.ferma()
    local q, a = dove(auto)
    if not q or not K.Cassone then
        scrivi("niente birra: l'auto non si legge")
        return
    end
    C = { auto = auto, x = q.x, y = q.y, z = q.z, a = a, cose = {} }
    local H = punto(C, a, M.VALORI.posa)
    local z = terreno(H.x, H.y, H.z + 0.5)
    C.terra = if z and math.abs(z - (H.z - 1)) <= 1 then z else H.z - 1
    C.cose.cassa = nuovo("cassa", CASSA)
end
-- la bottiglia di Hargrove: a terra solo se la posa non gliene mette una in mano
function M.sua(si: boolean)
    if not C or C.mossa or si == (C.cose.lui ~= nil) then
        return
    elseif si then
        C.cose.lui = nuovo("lui", BOTTIGLIA)
    else
        togli(C.cose.lui)
        C.cose.lui = nil
    end
end
-- c'e' una birra da prendere?
function M.offre(): boolean
    local c = if C then C.cose.cassa else nil
    return c ~= nil and c.stato == "pronta" and c.h ~= nil and base.esiste(c.h)
end
-- la cassa non si e' ancora nemmeno chiesta
function M.manca(): boolean
    local c = if C then C.cose.cassa else nil
    return c ~= nil and c.stato == "da_chiedere"
end
-- la cassa sta ancora arrivando
function M.arriva(): boolean
    local c = if C then C.cose.cassa else nil
    return c ~= nil and (c.stato == "da_chiedere" or c.stato == "chiesta")
end
-- a ogni tick mentre si aspetta. true = premuto. libero = niente arma in mano
function M.tasto(dt: number, libero: boolean): boolean
    if not libero or not M.offre() then
        via_prompt()
        return false
    end
    ritmo += dt
    if prompt and ritmo >= 1 then -- il gioco puo' toglierlo da solo
        ritmo = 0
        if not Prompt.exists(prompt) then
            prompt = nil
        end
    end
    if not prompt then
        local q = C.cose.cassa
        local ok, id = pcall(Prompt.at, q.x, q.y, q.terra + PULSANTE, K.T("pr_birra"))
        prompt = if ok then id else nil
    end
    return prompt ~= nil and Prompt.pressed(prompt) == true
end
function M.basta() -- scelta fatta, in un modo o nell'altro
    via_prompt()
end
function M.prende()
    via_prompt()
    mano = { t = 0 }
end
local function a_terra_io(perche: string)
    mano = nil
    scrivi("birra in mano: " .. perche .. ", la metto a terra")
    if C and not C.mossa then
        togli(C.cose.io)
        C.cose.io = nuovo("io", BOTTIGLIA)
    end
end
-- Dopo M.prende, quattro volte al secondo. true = Jason ha la birra in mano; oppure la sua bottiglia e' a terra, o non arrivera'
function M.servita(p: string, dt: number): boolean
    if mano then
        mano.t += dt
        if M.tiene(p) then
            scrivi("birra in mano: " .. M.come_sta(p))
            mano = nil
            return true
        elseif mano.chiesta then
            if mano.t >= IN_MANO then
                a_terra_io("chiesta e non arrivata, " .. M.come_sta(p))
            end
        elseif libero(p) then
            if M.avvia(p) then
                mano.t, mano.chiesta = 0, true
            else
                a_terra_io("rifiutata")
            end
        elseif mano.t >= LIBERO then
            a_terra_io("Jason non ha le mani libere, " .. M.come_sta(p))
        end
        return false
    end
    local o = if C then C.cose.io else nil
    return o == nil or o.stato == "pronta" or o.stato == "no" or o.stato == "tolta"
end
-- da capo: la bottiglia a terra di Jason non c'e' piu', e la birra si offre di nuovo. Quella che ha in mano resta sua
function M.rimetti(perche: string)
    via_prompt()
    mano = nil
    local o = if C then C.cose.io else nil
    if o then
        if o.h then
            scrivi("via la bottiglia di Jason: " .. perche)
        end
        togli(o)
        C.cose.io = nil
    end
end
-- quattro volte al secondo, anche in pausa: quello che va tolto si toglie sempre
function M.passo(dt: number, vivo: boolean, ferma_li: boolean)
    if C then
        local x, y = base.pos(C.auto)
        if not vivo then
            M.ferma()
        else
            if not C.mossa and (not ferma_li or not x or base.dist(x, y, C.x, C.y) > 0.3) then -- potrebbe passarci sopra
                C.mossa = true
                scrivi("l'auto si e' mossa: via le birre")
                via_prompt()
                for _, o in C.cose do
                    togli(o)
                end
            end
            oggetti_passo(dt)
        end
    end
    giro_t += dt
    if giro_t < 0.5 then
        return
    end
    giro_t = 0
    for i = #via, 1, -1 do
        if not base.esiste(via[i]) then
            libere[via[i]] = nil
            table.remove(via, i)
        elseif leva(via[i], false) then
            table.remove(via, i)
        end
    end
    for i = #tardi, 1, -1 do
        local o = tardi[i]
        local h, guardato = trova(o)
        o.t += if o.cieca and not guardato then 0 else 0.5 -- chiesta da lontano: conta solo quando si e' cercato davvero
        if h then
            scrivi(o.chi .. ": arrivata troppo tardi, la tolgo")
            table.insert(via, h)
            libere[h] = { t = 0 } -- mai fermata: si poteva prendere
        end
        if h or o.t > TARDI then
            table.remove(tardi, i)
        end
    end
end
function M.riposo(): boolean
    return C == nil and #via == 0 and #tardi == 0
end
function M.ferma()
    via_prompt()
    mano = nil
    if C then
        for _, o in C.cose do
            togli(o)
        end
        C = nil
    end
end
function M.subito() -- script scaricato: non ci sono altri giri
    M.ferma()
    for _, o in tardi do
        local h = trova(o, true)
        if h then
            table.insert(via, h)
            libere[h] = { t = 0 }
        end
    end
    for _, h in via do
        if base.esiste(h) then
            leva(h, true)
        end
    end
    via, tardi, libere = {}, {}, {}
end

---------------------------------------------------------------- prove da F4

-- spostarle no, cadrebbero: se ne fanno di nuove. Con la cassa si spostano anche le bottiglie a terra
local function rifai(chi: string)
    if not C or C.mossa then
        return
    end
    via_prompt()
    for nome, o in table.clone(C.cose) do
        if chi == "cassa" or nome ~= "cassa" then
            togli(o)
            C.cose[nome] = nuovo(nome, o.modello)
        end
    end
end
-- dal muso al parafango e ritorno
function M.scambia()
    M.DOVE = if M.DOVE == "muso" then "parafango" else "muso"
    M.VALORI.posa, M.VALORI.cassa, M.VALORI.bottiglia = POSTI[M.DOVE].posa, POSTI[M.DOVE].cassa, POSTI[M.DOVE].bottiglia
    rifai("cassa")
    M.scrivi_valori()
end
-- chi = "posa", "cassa"; verso = 1 o -1. 2 cm, 5 gradi. La posa la rimette assalto_incontro
function M.cambia(chi: string, asse: string, verso: number)
    local v = M.VALORI[chi]
    v[asse] = math.round((v[asse] + verso * (if asse == "gira" then 5 else 0.02)) * 1000) / 1000
    if chi ~= "posa" then
        rifai(chi)
    end
    M.scrivi_valori()
end
function M.scrivi_valori()
    local P, B, H = M.VALORI.posa, M.VALORI.cassa, M.VALORI.bottiglia
    scrivi(string.format("valori: %s, posa avanti %.2f lato %.2f su %.2f gira %.1f; cassa avanti %.2f lato %.2f su %.2f gira %.1f; bottiglia avanti %.2f lato %.2f su %.2f gira %.1f",
        M.DOVE, P.avanti, P.lato, P.su, P.gira, B.avanti, B.lato, B.su, B.gira, H.avanti, H.lato, H.su, H.gira))
end
function M.inizia(k: any, b: any, prompt_: any)
    K, base, Prompt = k, b, prompt_
end

return M
