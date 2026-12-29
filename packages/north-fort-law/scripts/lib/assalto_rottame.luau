--!strict
-- L'Impaler abbandonata nell'officina della Paradise Taxi: la refurtiva si consegna nel suo baule (deciso dall'utente, 28/12). Posto, modello e
-- allestimento scelti in gioco con lo Spooner. Il gesto e' quello che il gioco fa da Dunk con la borsa, visto col registro di ViceHook:
--   TASK::_TASK_VEHICLE_STORAGE_INTERACTION (persona, blocco di tipo 3): apre il baule e ci mette il borsone
--   TASK::_TASK_VEHICLE_ENTRY_INTERACT (persona, blocco di tipo 0, 1, 0): lo richiude, 2,6 s dopo
-- Provati in gioco il 28/12 su quest'auto: il borsone sparisce da Jason e l'inventario dell'auto non e' piu' -1.
-- Il baule sta chiuso a chiave e si apre solo per il gesto: quello che ci entra e' consegnato e non si riprende. Un baule non si puo' svuotare
-- (assalto_ritiro.luau): quando Jason e' lontano l'auto si toglie, e al ritorno ce n'e' una vuota. Mai chiudere a chiave tutta l'auto, ne'
-- segnarla non guidabile: il gioco toglie i tasti del baule e il borsone non entra. E' senza ruote e bloccata sul posto.
-- Se l'auto non c'e' o il gesto non va, la consegna si fa lo stesso senza (avvia torna false, o K.senza).
-- K = log, annuncia, esiste, morto, mano(p) (il borsone in mano, o nil), Cassone (cerca), casa() (si consegna in officina), leggi(p) -> { [oggetto] = quanti } o nil,
--     consegna(p, prima, dopo) -> pagato qualcosa, finita(p) (baule richiuso), senza(p) (gesto non riuscito, il borsone e' ancora addosso), strana() (entrato un borsone che non vale)
local M: any = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'
local Veicoli = require("@/assalto_veicoli")
local K: any = nil

local AUTO = "0x263BED25BE0A4AFA" -- impaler6
local VESTE = 0x91618A21 -- arrugginita e senza ruote
local Q = { x = -2371.13, y = 488.08, z = 2.70, yaw = math.rad(-147.4), pitch = math.rad(0.1), roll = math.rad(0.2) }
M.PUNTO = { x = Q.x + math.sin(Q.yaw) * 2.9, y = Q.y - math.cos(Q.yaw) * 2.9, z = 2.35 } -- dietro il baule
local BORSA = "0xCC8B2EC5037E818D" -- prop_am_con_bag_player_duffle_01a
local METTE, CHIUDE = "0x485347F7F7732E64", "0xF0472BBAAAD07D6D"
local PORTA, INVENTARIO, CHIAVE = "0x098A5D55219FEBD4", "0xE4281958371DFEEC", "0x6A33BF09560E28AE" -- angolo; inventario; SET_VEHICLE_INDIVIDUAL_DOORS_LOCKED
local SBATTE = "0xE02F15F695C3DB46" -- SET_VEHICLE_DOOR_SHUT
local BAULE, APERTO, CHIUSO = 5, 1, 2
local VICINO, LONTANO, PROVE = 60, 90, 3 -- metri; metri; auto chieste a ogni visita
local PAZIENZA = 9 -- secondi perche' il borsone entri

local auto: string? = nil
local pronta = false -- vestita, ferma e chiusa
local chiesta: any = nil -- { e, t }: arriva; { t } = si carica il modello
local prove, colpi, ritmo, t_pronta = 0, 0, 0, 0
local gesto: any = nil -- { p, fase, t, prima, q }
local tenuti: { buffer } = {} -- i blocchi dati al gioco non si liberano mentre il compito gira

function M.inizia(k: any)
    K = k
end
local function n(nome: string, firma: string, ...): any
    K.annuncia("rottame", nome)
    local ok, r = Nativi.prova(nome, firma, ...)
    return if ok then r else nil
end
local function da(x: number, y: number, q: any): number
    return math.sqrt((x - q.x) ^ 2 + (y - q.y) ^ 2)
end
local function c_e(): boolean
    return auto ~= nil and K.esiste(auto)
end
local function pieno(): boolean
    local id = n(INVENTARIO, "h->i32", auto)
    return type(id) == "number" and id ~= -1 and id ~= 0
end
local function chiave(come: number)
    n(CHIAVE, "h,i32,i32->", auto, BAULE, come)
end

-- Il borsone a tracolla. Con uno solo il gioco lo da' anche come quello in mano (28/12). Se quello trovato accanto a Jason e' un altro, sono
-- due e vale quello trovato: la roba di quello in mano non si legge, e non si paga
local function borsa(p: string): string?
    local mano, c = K.mano(p), nil
    local ok, x, y, z = Nativi.prova("ENTITY::GET_ENTITY_COORDS", "h,b->v3", p, true)
    if ok and type(x) == "number" then
        c = (K.Cassone.cerca({ x = x, y = y, z = z }, BORSA, 1.5))
    end
    return c or mano
end
-- entrato: l'auto ha qualcosa dentro e a Jason mancano dei pezzi, gli stessi in tre letture di fila (possono calare in momenti diversi).
-- Torna quelli che gli restano
local function entrato(g: any): any
    local ora = if pieno() then K.leggi(g.p) else nil
    local cala, uguale = false, g.letta ~= nil
    for item, q in if ora then g.prima else {} do
        cala = cala or ora[item] < q
        uguale = uguale and g.letta[item] == ora[item]
    end
    g.uguali = if cala and uguale then g.uguali + 1 else 0
    g.letta = ora
    if g.uguali < 2 then
        g.libero = nil
        return nil
    end
    if g.era and not g.libero then -- l'auto aveva gia' un borsone: "piena" non dice che c'e' entrato anche questo. Paga solo se per terra non c'e'
        local ok, x, y, z = Nativi.prova("ENTITY::GET_ENTITY_COORDS", "h,b->v3", g.p, true)
        if ok and type(x) == "number" then
            local h, guardato = K.Cassone.cerca({ x = x, y = y, z = z }, BORSA, 3)
            if h == nil then
                g.libero = guardato or g.t > 6 and not K.esiste(g.h) -- se cercare non si puo', vale che il borsone non c'e' piu'
            else -- ne ha un altro in mano: quello non conta, purche' questo non ci sia piu'
                g.libero = h == K.mano(g.p) and not K.esiste(g.h)
            end
        end
    end
    return if not g.era or g.libero then ora else nil
end

-- Il blocco per i due compiti, a un indirizzo multiplo di 16. L'indirizzo si legge dal testo del buffer e si controlla rileggendo la memoria:
-- se non torna non si chiama niente. Quanto e' lungo davvero non si sa: 4096 byte a zero
local FIRMA = "NorthFortLaw_28!"
local function blocco(tipo: number, cosa: string?): number?
    local b = buffer.create(4096)
    buffer.writestring(b, 0, FIRMA)
    local base = tonumber(string.match(tostring(b), "0x(%x+)") or "", 16)
    local dati: number? = nil
    for d = 0, 32, 8 do
        local ok, m = pcall(vise.memory.read, (base or 0) + d, 16)
        if base and ok and m and buffer.readstring(m, 0, 16) == FIRMA then
            dati = base + d
            break
        end
    end
    if not dati then
        K.log("rottame: indirizzo dei dati non sicuro, niente gesto")
        return nil
    end
    buffer.fill(b, 0, 0)
    local qui = (16 - dati % 16) % 16
    buffer.writeu32(b, qui + 0x04, tipo)
    buffer.writestring(b, qui + 0x10, auto :: string)
    buffer.writeu32(b, qui + 0x34, 2)
    if cosa then
        buffer.writestring(b, qui + 0x44, cosa)
    end
    table.insert(tenuti, b)
    if #tenuti > 8 then -- i piu' vecchi sono di gesti finiti da un pezzo
        table.remove(tenuti, 1)
    end
    return dati + qui
end

---------------------------------------------------------------- l'auto

-- non la si aspetta piu': assalto_veicoli deve saperlo, o non ne farebbe chiedere un'altra
local function rinuncia()
    if chiesta and chiesta.e then
        Veicoli.persa(chiesta.e)
    end
    chiesta = nil
end
-- quel punto cade sull'Impaler, o quasi? Il taxi dell'officina e l'auto di Jason stanno parallele, a tre metri e mezzo di lato: non danno noia
local function addosso(h: string): boolean
    local ok, x, y = Nativi.prova("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
    if not ok or type(x) ~= "number" then
        return true
    end
    local ax, ay = x - Q.x, y - Q.y
    local lungo, largo = -ax * math.sin(Q.yaw) + ay * math.cos(Q.yaw), ax * math.cos(Q.yaw) + ay * math.sin(Q.yaw)
    return math.abs(lungo) < 5.5 and math.abs(largo) < 2.6
end

local function sistema()
    n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", auto, true, true)
    n("VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH", "h,u32->", auto, VESTE)
    n("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", AUTO)
    pronta, t_pronta = false, 0
end
local function ferma()
    n("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", auto, Q.x, Q.y, Q.z, false, false, false, 0.0)
    n("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", auto, Q.pitch, Q.roll, Q.yaw, 2, true) -- radianti
    n("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", auto, true)
    chiave(CHIUSO)
    pronta = true
    K.log("rottame: al suo posto")
end
local function cerca(p: string, d: number, dt: number)
    -- una ricerca sola: tra una e l'altra il gioco vuole una pausa. L'Impaler puo' essere anche quella rimasta da un caricamento
    local l, _, certo = Veicoli.lista({ tipo = "auto", x = Q.x, y = Q.y, z = Q.z }, 6, p)
    local altra = false
    for _, c in l or {} do
        local ok, m = Nativi.prova("ENTITY::GET_ENTITY_MODEL", "h->u64", c.h)
        if ok and string.upper(tostring(m)) == string.upper(AUTO) and c.d < 2.5 then
            if chiesta and chiesta.e then
                Veicoli.arrivata(chiesta.e)
            end
            auto, chiesta = c.h, nil
            sistema()
            return
        end
        altra = altra or addosso(c.h)
    end
    if chiesta then
        chiesta.t += dt
        if not chiesta.e then
            if altra or d <= 4 then -- intanto e' arrivato qualcuno al suo posto
                chiesta = nil
            elseif n("STREAMING::HAS_MODEL_LOADED", "u64->b", AUTO) == true then
                local r = n("VISE::_CREATE_VEHICLE", "u64,v3,f32->i32", AUTO, Q.x, Q.y, Q.z + 0.3, Q.yaw)
                if r == 1 then
                    chiesta = { t = 0, e = Veicoli.chiesta({ chi = "rottame", tipo = "auto", nome = "Impaler", modello = AUTO, x = Q.x, y = Q.y, z = Q.z }) }
                else
                    K.log("rottame: rifiutata: " .. tostring(r))
                    chiesta = nil
                end
            elseif chiesta.t > 10 then
                chiesta = nil
            end
        elseif chiesta.t > 15 then
            rinuncia()
        end
    elseif l and certo and not altra and prove < PROVE and not Veicoli.recente("rottame") then
        prove += 1
        n("STREAMING::REQUEST_MODEL", "u64->", AUTO)
        chiesta = { t = 0 }
    end
end
local function via()
    if not c_e() then
        auto, pronta, colpi = nil, false, 0
    elseif colpi < 6 then
        colpi += 1
        local _, dice = Veicoli.togli_auto(auto :: string)
        if colpi == 1 or colpi == 6 then
            K.log("rottame: tolta: " .. dice)
        end
    else
        Veicoli.libera(auto :: string)
        auto, pronta, colpi = nil, false, 0
    end
end

---------------------------------------------------------------- il gesto

function M.occupato(): boolean
    return gesto ~= nil
end
-- true = e' partito, e ci pensa lui. false = si consegna senza
function M.avvia(p: string): boolean
    if gesto then
        return true
    end
    local h = if c_e() and pronta then borsa(p) else nil
    local prima = if h then K.leggi(p) else nil
    if not h or not prima then
        K.log("rottame: senza gesto: " .. (if not c_e() or not pronta then "l'auto non e' pronta" elseif not h then "borsone non trovato" else "borsa non letta"))
        return false
    end
    local at = blocco(3, h)
    if not at then
        return false
    end
    local era = pieno()
    chiave(APERTO)
    if n(METTE, "h,u64->b", p, at) ~= true then
        chiave(CHIUSO)
        K.log("rottame: gesto rifiutato")
        return false
    end
    gesto = { p = p, h = h, fase = "mette", t = 0, prima = prima, uguali = 0, via = 0, era = era }
    return true
end
local function richiudi(g: any)
    local at = blocco(0, nil)
    if at then
        n(CHIUDE, "h,u64,i32,i32->b", g.p, at, 1, 0)
    end
    g.fase, g.t = "chiude", 0
end
local function gesto_passo(p: string, dt: number)
    local g = gesto
    g.t += dt
    g.ritmo = (g.ritmo or 0) + dt
    if g.ritmo < 0.1 then
        return
    end
    g.ritmo = 0
    if not c_e() then
        gesto = nil
        K.log("rottame: l'auto e' sparita durante il gesto")
        return
    end
    -- entrato: si paga subito, qualunque cosa succeda dopo. Anche se entra tardi, mentre il baule si richiude
    local dopo = if g.pagato == nil then entrato(g) else nil
    if dopo then
        g.pagato = false -- se la paga va in errore a meta' non si ripete
        g.pagato = K.consegna(g.p, g.prima, dopo)
        g.senza, g.sbagliato = false, not g.pagato
        if g.fase == "mette" then
            g.fase, g.t = "aspetta", 0
        end
    end
    if g.fase == "mette" then
        local fuori = p ~= g.p or K.morto(g.p)
        -- il borsone scelto non ce l'ha piu' e a Jason non manca niente: era quello in mano, di cui non si legge la roba
        g.via = if not fuori and not K.esiste(g.h) and pieno() then g.via + 0.1 else 0
        if g.via >= 2 then
            g.sbagliato = true
            K.log("rottame: e' entrato un altro borsone, non contato")
            richiudi(g)
        elseif fuori or g.t > PAZIENZA then
            g.senza = not fuori
            K.log("rottame: il borsone non e' entrato" .. (if fuori then ": non c'e' piu' Jason" else ""))
            richiudi(g)
        end
    elseif g.fase == "aspetta" then
        if g.t >= 1 then
            richiudi(g)
        end
    elseif g.fase == "chiude" then
        local angolo = n(PORTA, "h,i32->f32", auto, BAULE)
        local chiuso = type(angolo) == "number" and angolo < 0.05
        if not chiuso and g.t > 5 and not g.sbatte then -- Jason e' stato interrotto: la chiave su un baule aperto non serve a niente
            g.sbatte = true
            n(SBATTE, "h,i32,b->", auto, BAULE, true)
        elseif g.t > 1 and chiuso or g.t > 6 then
            gesto = nil
            if g.sbagliato then -- non e' chiuso a chiave: lo si riprende col tasto del gioco
                M.lasciato = true
                K.strana()
            else
                chiave(CHIUSO)
            end
            if g.senza then
                local ora = K.leggi(p)
                for item, q in g.prima do -- quello che gli manca non si sa dov'e' finito: non si consegna niente al suo posto
                    g.senza = g.senza and ora ~= nil and (ora :: any)[item] >= q
                end
            end
            if g.senza and p == g.p then
                K.senza(p)
            elseif g.pagato and p == g.p then
                K.finita(p)
            end
        end
    end
end

function M.passo(p: string, px: number, py: number, dt: number)
    if gesto then
        gesto_passo(p, dt)
        return
    end
    ritmo += dt
    if ritmo < 0.5 then
        return
    end
    local t = ritmo
    ritmo = 0
    local d = da(px, py, Q)
    if d > LONTANO or not K.casa() then
        if auto then
            via()
        end
        rinuncia()
        prove, M.lasciato = 0, nil
    elseif c_e() then
        colpi = 0
        if M.lasciato and not pieno() then -- l'ha ripreso
            M.lasciato = nil
            chiave(CHIUSO)
        end
        if not pronta then -- l'allestimento toglie le ruote: si ferma dopo, quando ha finito di cambiare
            t_pronta += t
            if t_pronta >= 1 then
                ferma()
            end
        end
    elseif d < VICINO then
        auto, pronta = nil, false
        if (d > 4 or chiesta) and K.Cassone.calma() then -- mai addosso a Jason, ne' subito dopo un caricamento o un salto
            cerca(p, d, t)
        end
    end
end
-- un'altra partita: l'auto si ricerca
function M.scorda()
    rinuncia()
    gesto, auto, pronta, prove, M.lasciato = nil, nil, false, 0, nil
end
function M.via()
    if c_e() then
        if gesto then -- col compito in corso non si tocca: ci pensa il gioco
            Veicoli.libera(auto :: string)
        else
            via()
        end
    end
    rinuncia()
    gesto, auto, pronta = nil, nil, false
end

return M
