--!strict
-- Dopo mezzanotte la roba pagata sparisce davvero: il taxi dell'officina che ce l'ha nel baule viene tolto quando Jason e' a 60-150 m, anche
-- mentre ci torna (lo trova assalto_baule) e anche se guarda di la': e' dentro l'officina, e chi va dritto alla busta lo ha sempre davanti.
-- Piu' vicino solo se da due secondi non lo inquadra, mai sotto i 12 m.
-- Il gioco rimette il suo (il taxi cambia ogni volta); se non lo fa, c'e' gia' il prompt di ripiego dietro il suo posto.
-- Svuotare il baule non si puo': INVENTORY::_REMOVE_INVENTORY_ITEM(S)_BY_GUID provate in gioco il 22/12 rispondono 0 (solo armi),
-- WEAPON::_REMOVE_WEAPON_FROM_PED_BY_GUID vuole una persona, _INVENTORY_USE_STACKABLE_ITEM vuole un puntatore dentro la richiesta.
-- Si toglie solo se tutto quello che c'e' dentro si legge ed e' la roba contata e pagata: con altro dentro, o nel dubbio, il taxi resta.
-- Un inventario ha 13 contenitori in cima (0-12, VISE inventory-weapons-combat): si guardano tutti, e basta un oggetto in un altro.
-- Resta anche se e' di una missione o di un altro script, o se si e' visto Jason guidarlo. Tipo 1-6 = del traffico; 7 = missione, mai; 8 =
-- "replay" (VISE, Kerosene world.cpp): lo hanno sia il taxi dell'officina (letto in gioco il 25/12) sia le auto che Jason ordina, e non dice di chi
-- e'. Con l'8 vale solo la roba contata e pagata da noi. Non e' escluso di sicuro solo un taxi suo consegnato li' senza che l'abbia mai guidato. Nessuna lettura provata dice se un'auto e' registrata a nome suo. Se resta, una riga nel log dice perche', col tipo letto.
-- Il baule si legge (visto in gioco il 25/12): dentro c'e' anche l'armadietto delle armi, che e' solo un contenitore. Se il taxi resta per
-- quello che c'e' dentro, il log scrive tutto l'albero. DA VEDERE IN GIOCO: se quel taxi se ne va, se il gioco ne rimette uno.
local Veicoli = require("@/assalto_veicoli")
local M = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'

local INVENTARIO = "0xE4281958371DFEEC" -- inventario di un veicolo (-1 = vuoto)
local DA, A = 60, 150 -- metri tra Jason e il taxi
local VICINO, NASCOSTO = 12, 2 -- piu' vicino di DA: metri, e secondi di fila fuori dallo schermo
local LETTURE, COLPI = 6, 6 -- letture, due al secondo; prove, una al secondo
local NODI, RIGHE = 60, 25 -- oggetti letti in un baule; righe dell'albero nel log
local ARMI = 0x7A2BBA25
-- contenitori noti e il posto in cui stanno: vuoti non contano. Nessuna fonte elenca quelli di un baule: sono i soli che si conoscono come
-- oggetti nell'inventario di Jason. C4DE1C03 (attrezzi), B0117842 (munizioni) e DFB35A06 (tasche) sono posti, non contenitori: quello che
-- ci sta e' gia' roba sua, e il taxi resta.
local CONTENITORI: { [number]: number } = {
    [ARMI] = 0x5FF915FB, -- armadietto delle armi (Kerosene weapons.cpp)
    [0x350BCC77] = 0x3DABBFA7, -- guardaroba (Kerosene wardrobe.cpp)
    [0xADD53A2D] = 0x5E21B84F, -- borse portate (esempio Stash Bag di Kerosene)
}
local POSTI_ARMI = { [0x7A78C04D] = true, [0x1D2757A5] = true, [0xB0D77466] = true } -- dentro l'armadietto: armi, da lancio, messe via
local ritmo = 0

type Scheda = { guid: string, tipo: number, padre: string, posto: number, n: number, figli: number, buona: boolean }

local function vuoto(g: string): boolean
    return g == string.rep("\0", 16) or g == string.rep("\255", 16)
end
-- la scheda di un oggetto: 0x10 oggetto, 0x14 contenitore, 0x24 posto, 0x30 quantita', 0x38 quanti ne contiene, 0x3C scaduto
local function leggi(b: buffer): Scheda
    return { guid = buffer.readstring(b, 0, 16), tipo = buffer.readu32(b, 0x10), padre = buffer.readstring(b, 0x14, 16), posto = buffer.readu32(b, 0x24), n = buffer.readu32(b, 0x30),
        figli = buffer.readu32(b, 0x38), buona = buffer.readu32(b, 0x34) == 0 and buffer.readu8(b, 0x3C) == 0 }
end
local function con(g: string): buffer -- largo e azzerato, come per la borsa
    local b = buffer.create(256)
    buffer.writestring(b, 0, g)
    return b
end

local function lettore(K: any, inv: number)
    local function n(nome: string, firma: string, ...): any
        K.annuncia("ritiro", nome)
        local ok, r = Nativi.prova(nome, firma, ...)
        return if ok then r else nil
    end
    local function scheda(g: string): Scheda?
        local b = buffer.create(256)
        local s = if n("INVENTORY::INVENTORY_GET_INVENTORY_ITEM", "i32,buf,buf,b->b", inv, con(g), b, false) == true then leggi(b) else nil
        return if s and s.guid == g then s else nil
    end
    local function figlio(g: string, i: number): Scheda?
        local b = buffer.create(256)
        return if n("INVENTORY::_INVENTORY_GET_INVENTORY_ITEM_CHILD", "i32,buf,i32,buf->b", inv, con(g), i, b) == true then leggi(b) else nil
    end
    local visti = 0
    -- quello che sta in un contenitore: tutto, o il perche' no
    local function figli(s: Scheda): ({ Scheda }, string?)
        local l = {}
        for i = 0, s.figli - 1 do
            visti += 1
            if visti > NODI then
                return l, "troppi oggetti"
            end
            local f = figlio(s.guid, i)
            if not f or f.padre ~= s.guid or not f.buona then
                return l, string.format("un oggetto dentro %08X non si legge", s.tipo)
            end
            table.insert(l, f)
        end
        return l, nil
    end
    return n, scheda, figlio, figli
end

-- tutto il contenuto nel log, dall'alto, un livello alla volta. Vero se si e' letto tutto
local function albero(K: any, inv: number, radice: string?): boolean
    local n, scheda, figlio = lettore(K, inv)
    local fila: { any }, righe, intero = {}, {}, true
    local function in_cima(g: string, dove: string)
        local s = scheda(g)
        if s then
            table.insert(fila, { s = s, dove = dove, padre = "nessuno" })
        else
            intero = false
            table.insert(righe, dove .. ": non si legge")
        end
    end
    for posto = 0, 12 do
        local out = buffer.create(256)
        local c_e = n("INVENTORY::_INVENTORY_FIND_GUID_AT_SLOT", "i32,i32,buf->b", inv, posto, out)
        local g = buffer.readstring(out, 0, 16)
        if c_e == nil then
            intero = false
            table.insert(righe, posto .. ": non si legge")
        elseif c_e == true and not vuoto(g) then
            in_cima(g, tostring(posto))
            if g == radice then
                radice = nil
            end
        end
    end
    if radice then
        in_cima(radice, "fuori dalla cima")
    end
    local i = 1
    while fila[i] and #righe < RIGHE do
        local f = fila[i]
        local s = f.s :: Scheda
        i += 1
        table.insert(righe, string.format("%s: oggetto %08X, posto %08X, dentro %s, x%d, figli %d%s", f.dove, s.tipo, s.posto, f.padre, s.n, s.figli,
            if s.buona then "" else ", non valido"))
        for k = 0, s.figli - 1 do
            if #fila >= NODI or #righe >= RIGHE then
                break
            end
            local c = figlio(s.guid, k)
            if c then
                table.insert(fila, { s = c, dove = f.dove .. "." .. k, padre = string.format("%08X", s.tipo) })
            else
                intero = false
                table.insert(righe, f.dove .. "." .. k .. ": non si legge")
            end
        end
    end
    K.log(string.format("ritiro: albero del baule, inventario %d, %d righe%s", inv, #righe, if fila[i] then ", non tutto" else ""))
    for _, r in righe do
        K.log("ritiro:   " .. r)
    end
    return intero
end

-- dalla roba nostra in su, fino in cima: la cima, i contenitori attraversati e i loro tipi. O il perche' no
local function sali(n: any, scheda: any, inv: number, nostri: { [number]: number }): (string?, any, any, string?)
    local radice: string? = nil
    local padri, borsoni = {}, {}
    for item in nostri do
        local posto = n("ITEMDATABASE::_ITEMDATABASE_GET_DEFAULT_ITEM_SLOT", "u32,u32,u32->u32", item, 0, 0)
        local out = buffer.create(256)
        if type(posto) == "number" and n("INVENTORY::INVENTORY_GET_GUID_FROM_ITEMID", "i32,buf,u32,u32,buf->b", inv, buffer.create(256), item, posto, out) == true then
            local s = scheda(buffer.readstring(out, 0, 16))
            if not s or s.tipo ~= item then
                return nil, padri, borsoni, "scheda di un oggetto non letta"
            end
            local giri = 0
            while not vuoto(s.padre) do
                giri += 1
                s = if giri <= 8 then scheda(s.padre) else nil
                if not s then
                    return nil, padri, borsoni, "contenitore non letto"
                end
                padri[s.guid] = true
                if not vuoto(s.padre) then
                    borsoni[s.tipo] = true
                end
            end
            if giri == 0 or (radice and radice ~= s.guid) then
                return nil, padri, borsoni, "contenitore sconosciuto"
            end
            radice = s.guid
        end
    end
    return radice, padri, borsoni, if radice then nil else "la roba contata non si trova"
end
-- alla consegna, solo per il log: che cosa c'e' nei contenitori che hanno dentro roba nostra. Non cambia nessuna regola
function M.contenuto(K: any, inv: number, nostri: { [number]: number }): string
    local n, scheda, _, figli = lettore(K, inv)
    local radice, _, _, perche = sali(n, scheda, inv, nostri)
    local cima = if radice then scheda(radice) else nil
    if not cima then
        return "non letto, " .. (perche or "contenitore non letto")
    end
    local dice = {}
    local function giu(s: Scheda)
        local l, no = figli(s)
        local borsa = false
        for _, f in l do
            borsa = borsa or nostri[f.tipo] ~= nil
        end
        for _, f in l do
            if borsa and #dice < RIGHE then
                table.insert(dice, string.format("%08X x%d%s", f.tipo, f.n, if K.valori[f.tipo] then "" else " NON IN ELENCO"))
            end
            if f.figli > 0 then
                giu(f)
            end
        end
        if no then
            table.insert(dice, no)
        end
    end
    giu(cima)
    return table.concat(dice, ", ")
end

-- quanti pezzi di `nostri` ci sono davvero in quell'inventario. nil se qualcosa non si legge: solo un conto intero vale
function M.quanti(K: any, inv: number, nostri: { [number]: number }): { [number]: number }?
    local n, scheda, _, figli = lettore(K, inv)
    local radice = sali(n, scheda, inv, nostri)
    if not radice then
        return nil
    end
    local tot: { [number]: number }, visti: { [string]: boolean } = {}, {}
    local function giu(g: string): boolean
        if visti[g] then
            return true
        end
        visti[g] = true
        local s = scheda(g)
        if not s then
            return false
        end
        local l, no = figli(s)
        if no then
            return false
        end
        for _, f in l do
            if nostri[f.tipo] then
                tot[f.tipo] = (tot[f.tipo] or 0) + f.n
            end
            if f.figli > 0 and not giu(f.guid) then
                return false
            end
        end
        return true
    end
    if not giu(radice) then
        return nil
    end
    for posto = 0, 12 do
        local out = buffer.create(256)
        local c_e = n("INVENTORY::_INVENTORY_FIND_GUID_AT_SLOT", "i32,i32,buf->b", inv, posto, out)
        local g = buffer.readstring(out, 0, 16)
        if c_e == nil or c_e == true and not vuoto(g) and not giu(g) then
            return nil
        end
    end
    return tot
end

-- tutto quello che c'e' in quell'inventario. Vero solo se si e' letto tutto e non c'e' altro che `nostri` (al massimo tanti cosi') e
-- contenitori noti vuoti. Il quarto valore: la cima della roba nostra
function M.solo_nostri(K: any, inv: number, nostri: { [number]: number }): (boolean, string, { [number]: number }?, string?)
    local n, scheda, _, figli = lettore(K, inv)
    local radice, padri, borsoni, perche = sali(n, scheda, inv, nostri)
    if not radice then
        return false, perche or ""
    end
    -- e di nuovo in giu', guardando tutto
    local tot: { [number]: number } = {}
    local function struttura(s: Scheda): boolean -- un contenitore noto, al suo posto
        local posto = CONTENITORI[s.tipo]
        return posto ~= nil and (s.posto == posto or s.posto == n("ITEMDATABASE::_ITEMDATABASE_GET_DEFAULT_ITEM_SLOT", "u32,u32,u32->u32", s.tipo, 0, 0))
    end
    local function altro(f: Scheda, s: Scheda): string
        return string.format("%s: %08X x%d in %08X, posto %08X", if s.tipo == ARMI or POSTI_ARMI[f.posto] then "ci sono armi di Jason" else "c'e' altro",
            f.tipo, f.n, s.tipo, f.posto)
    end
    local function occupato(s: Scheda): string? -- dentro ci puo' essere solo un altro contenitore noto, vuoto anche lui
        local l, no = figli(s)
        for _, f in l do
            no = if struttura(f) then occupato(f) else altro(f, s)
            if no then
                return no
            end
        end
        return no
    end
    local function giu(s: Scheda): string?
        local l, no = figli(s)
        if no then
            return no
        end
        for _, f in l do
            if nostri[f.tipo] and f.figli == 0 then
                tot[f.tipo] = (tot[f.tipo] or 0) + f.n
            elseif padri[f.guid] or (borsoni[f.tipo] and f.figli > 0) then
                no = giu(f)
            elseif struttura(f) then
                no = occupato(f)
            else
                no = altro(f, s)
            end
            if no then
                return no
            end
        end
        return nil
    end
    local cima = scheda(radice)
    local no = if cima then giu(cima) else "contenitore non letto"
    if no then
        return false, no, nil, radice
    end
    local trovata = false
    for posto = 0, 12 do
        local out = buffer.create(256)
        local c_e = n("INVENTORY::_INVENTORY_FIND_GUID_AT_SLOT", "i32,i32,buf->b", inv, posto, out)
        local g = buffer.readstring(out, 0, 16)
        if c_e == nil then
            return false, "contenitori non letti", nil, radice
        elseif c_e == true and (g == radice or padri[g]) then
            -- nel baule vero (visto in gioco il 27/12) in cima c'e' un contenitore che sta a sua volta dentro la radice: se e' tra quelli della
            -- roba nostra, quello che contiene si e' gia' guardato tutto scendendo dalla radice
            trovata = true
        elseif c_e == true and not vuoto(g) then
            local s = scheda(g)
            local pieno = if s then occupato(s) else "non letto"
            if pieno then
                return false, string.format("nel contenitore %d: %s", posto, pieno), nil, radice
            end
        end
    end
    if not trovata then
        return false, "il contenitore della roba non e' tra quelli in cima", nil, radice
    end
    local dice, qualcosa = {}, false
    for item, q in tot do
        if q > nostri[item] then
            return false, string.format("%08X: %d, ma i pagati erano %d", item, q, nostri[item]), nil, radice
        end
        qualcosa = qualcosa or q > 0
        table.insert(dice, string.format("%08X x%d", item, q))
    end
    return qualcosa, if qualcosa then table.concat(dice, ", ") else "la roba contata non si trova", tot, radice
end

-- a ogni giro del baule. taxi = { [auto] = { lotti, vecchi } }; g = { x, y, modelli, porta, usata(h), sua(h), pagati(c, tipo), svuotato(), visto(h) } da assalto_baule
function M.passo(K: any, p: string, px: number, py: number, t: number, libero: boolean, taxi: { [string]: any }, g: any)
    for h, c in taxi do -- si guarda a ogni giro: basta un attimo sullo schermo per ricominciare
        if next(c.vecchi) and #c.lotti == 0 and not c.tieni and K.esiste(h) then
            local d = K.base.lontano_da(h, px, py)
            c.nascosto = if d >= VICINO and d <= DA and g.visto(h) == false then (c.nascosto or 0) + t else 0
            c.pausa = math.max(0, (c.pausa or 0) - t)
        end
    end
    ritmo += t
    if ritmo < 0.5 then -- in auto da 150 a 60 m ci vogliono tre secondi
        return
    end
    ritmo = 0
    local function scrivi(testo: string)
        K.log("ritiro: " .. testo)
    end
    local function resta(h: string, c: any, perche: string) -- una riga per motivo e per modo
        local d = K.base.lontano_da(h, px, py)
        local modo = if d > DA then "da lontano" else "fuori dallo schermo"
        if c.perche ~= perche .. modo then
            c.perche = perche .. modo
            local _, tipo = Nativi.prova("ENTITY::GET_ENTITY_POPULATION_TYPE", "h->u32", h)
            local _, suo = Nativi.prova("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", h)
            scrivi(string.format("lascio il taxi com'e': %s (popolazione %s, protetto %s), provato %s, a %.0f m", perche, tostring(tipo), tostring(suo), modo, d))
        end
        if c.presa then -- l'avevamo presa per toglierla: torna del gioco
            c.presa = nil
            Veicoli.libera(h)
        end
    end
    for h, c in taxi do
        if c.tieni == "letture" and not c.riletto and K.esiste(h) and K.base.lontano_da(h, px, py) <= DA then
            c.riletto, c.tieni, c.letture = true, nil, nil -- da lontano non si leggeva: si riprova da qui
        end
        if next(c.vecchi) == nil or #c.lotti > 0 or c.tieni then
            continue
        end
        if not K.esiste(h) then
            if c.colpi then
                scrivi("il taxi con la roba pagata e' stato portato via, prove " .. c.colpi)
                taxi[h] = nil
                g.svuotato()
                return
            end
            continue
        end
        local d = K.base.lontano_da(h, px, py)
        local usata = g.usata(h) -- sempre: l'ultima auto guidata cambia
        if not libero or d > A or d <= DA and (c.nascosto or 0) < NASCOSTO then
            if c.presa then
                c.presa = nil
                Veicoli.libera(h)
            end
            continue
        end
        if (c.pausa or 0) > 0 then -- tra una prova e l'altra resta presa
            continue
        end
        local porta, posto = g.porta(h), K.base.lontano_da(h, g.x, g.y)
        local adesso = if posto > 4 then string.format("non e' al posto dell'officina, %.0f m", posto)
            elseif not g.modelli[K.base.modello(h)] then "non e' un taxi, " .. tostring(K.base.modello(h))
            elseif porta == nil or porta > 0.05 then "baule aperto, o non si legge"
            elseif K.mano(p) ~= nil then "Jason ha un borsone in mano"
            elseif usata then "l'ha guidato Jason, o non si legge"
            elseif not Veicoli.vuota(h) then "c'e' qualcuno dentro, o non si legge"
            elseif g.in_taxi() then "Jason e' su un taxi, puo' essere un turno" else nil
        if adesso then -- puo' cambiare: si riguarda ogni secondo
            resta(h, c, adesso)
            continue
        end
        local okp, tipo = Nativi.prova("ENTITY::GET_ENTITY_POPULATION_TYPE", "h->u32", h)
        if not c.colpi then
            local no = if not okp or type(tipo) ~= "number" or tipo < 1 or (tipo > 6 and tipo ~= 8) then "e' di una missione o di un altro script, tipo " .. tostring(tipo)
                elseif g.sua(h) then "puo' essere l'auto di Jason, lasciata li' prima di un riavvio" else nil
            if no then
                c.tieni = true
                resta(h, c, no)
                return
            end
        end
        if (c.colpi or 0) >= COLPI then
            c.tieni, c.colpi, c.presa = true, nil, nil
            Veicoli.libera(h)
            scrivi("il taxi non se ne va: resta, con la roba gia' pagata dentro")
            return
        end
        local ok, inv = Nativi.prova(INVENTARIO, "h->i32", h)
        if ok and (inv == -1 or inv == 0) then
            c.vecchi = {}
            g.svuotato()
            scrivi("il baule e' gia' vuoto")
            return
        end
        local si, dice, _, radice = false, "inventario non letto", nil, nil :: string?
        if ok and type(inv) == "number" then
            si, dice, _, radice = M.solo_nostri(K, inv, g.pagati(c, tipo))
        end
        if not si then
            c.letture = (c.letture or 0) + 1
            if c.letture >= LETTURE then
                c.tieni = "letture"
                resta(h, c, dice)
                if ok and type(inv) == "number" and not c.albero then -- uno per taxi; se non si e' letto tutto, un altro da vicino
                    c.albero = albero(K, inv, radice)
                end
            end
            return
        end
        if not c.colpi then
            scrivi(string.format("nel baule solo roba pagata (%s): tolgo il taxi, %s, a %.0f m da te, popolazione %s", dice, if d > DA then "da lontano" else "fuori dallo schermo", d, tostring(tipo)))
        end
        c.colpi, c.presa, c.pausa = (c.colpi or 0) + 1, true, 1 -- il gioco puo' toglierlo un attimo dopo
        local _, risposte = Veicoli.togli_auto(h)
        scrivi(string.format("prova %d: popolazione %s, %s", c.colpi, tostring(tipo), risposte))
        return
    end
end

-- lo script si ferma: un taxi preso a meta' torna del gioco
function M.via(taxi: { [string]: any })
    for h, c in taxi do
        if c.presa then
            c.presa = nil
            Veicoli.libera(h)
        end
    end
end

return M
