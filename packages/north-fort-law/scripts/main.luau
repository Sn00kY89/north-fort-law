-- CODENAME: NORTH FORT LAW - a VISE (VODKA) Luau script for GTA VI. Version 0.9.0.
-- Raid the game's gang hideouts with the police on your side. Put on the gear in the trailer in Balsero, clear the hideout
-- Lieutenant Hargrove orders in the phone app, take the illegal goods and hand them in at the Paradise Taxi workshop. At midnight the police
-- collect them, and your share waits in cash in the trailer's safe. How to install and use it: README.md.

local VERSIONE = "0.9.0"
-- decide solo come parte un giocatore nuovo: true = con la storia, niente app e nessun covo finche' Hargrove non gli scrive (deciso dall'utente, 28/12);
-- false = con l'app e tutti i covi, come nella 0.5.0: serve solo ai controlli
local INTRO_PRONTA = true

local GameUI = require("game_ui")
local MenuBridge = require("menu_bridge")
local Prompt = require("prompt_helpers")
local NpcDirector = require("npc_director")
local Cassone = require("@/assalto_cassone")
local Rinforzi = require("@/assalto_rinforzi")
local Scudo = require("@/assalto_scudo")
local Stato = require("@/assalto_stato")
local Casa = require("@/assalto_casa")
local Messaggi = require("@/assalto_messaggi")
local Baule = require("@/assalto_baule")
local Busta = require("@/assalto_busta")
local Ordine = require("@/assalto_ordine")
local Quota = require("@/assalto_quota")
local Fuori = require("@/assalto_fuori")
local Nativi = require("@/assalto_nativi")

---------------------------------------------------------------- impostazioni

-- la tenuta SWAT (codice SG2-J-JM2W1-G0A08-2B88W-9XR3B-M2NT0-730DQ-465W0-V3, piu' il cappello Police di prima):
-- [capo, modo di indossarlo, etichette dei tuoi vestiti che sostituisce, modo di riserva se il gioco rifiuta il primo]
local TENUTA: { any } = {
    -- maglia SWAT: 19A78FBC e' quella intera (basetopscrew ... _full). EB7FF01D, quella del codice, e' tagliata per stare sotto il
    -- giubbotto (..._alt_00): quando l'armatura finisce e il gioco toglie il giubbotto si vedeva il buco (visto in gioco il 24/12)
    { 0xC3CFB786, 0x19A78FBC, { "tops", "tshirts" }, 0xEB7FF01D },
    { 0xFFFC9516, 0x3B218482, { "bottoms", "shorts" } }, -- pantaloni SWAT
    { 0x4EFA7DCE, 0x44E21C90, { "shoes", "footwear" } }, -- stivali SWAT
    { 0x5599FB5B, 0x44E21C90 }, { 0xF6343F87, 0x44E21C90 }, { 0x7824CA27, 0x44E21C90 }, -- giubbotto, braccia, gambe
    { 0x03B49E0F, 0xF4FA40F6 }, { 0xAC6B0B9B, 0x1465A09B }, -- cinturone della polizia, cappello Police
}
local NATIVE_KIT_IN_COLLECTION = "0x702229C7017811F7" -- i32,u64->b: come Leonida aggiungeva il giubbotto

-- i covi del gioco: i 15 campi criminali e le 26 basi delle 8 gang, con le coordinate dei file del gioco
-- (GTAVIMap di jeanropke, data/gtavi/native-criminal-compounds.json e native-operation-regions.json);
-- il quartiere e' il piu' vicino tra i luoghi di Kerosene. r = raggio dell'edificio in metri dove la gang riempie anche le strade (senza, 120). Altri covi si aggiungono dal menu F4.
-- contea = "dentro" o "fuori" da Vice-Dale, dove vale il distintivo di Hargrove. Quelli scoperti dal giocatore non ce l'hanno: non si sa
-- via = tolto: c'e' solo nell'edizione Ultimate, qui la gang non arriva mai (utente, 01/01/2027). La riga resta, per i numeri qui sotto
-- NON CAMBIARE L'ORDINE, e aggiungere solo in fondo: nella partita il giro dei covi e' scritto col numero del posto (gir, assalto_stato.luau)
local COVI = {
    { nome = "Criminali - Salton", contea = "dentro", gang = "Criminali", x = -1434.4, y = -1343.8, z = 2.9 },
    { nome = "Criminali - Rialto Islands", contea = "dentro", gang = "Criminali", x = 489.2, y = 1212.5, z = 3.0 },
    { nome = "Criminali - Mariana County 1", contea = "fuori", gang = "Criminali", x = -5337.0, y = -1176.0, z = 38.0 },
    { nome = "Criminali - Balsero", contea = "dentro", gang = "Criminali", x = -2348.7, y = 693.5, z = 4.4 },
    { nome = "Criminali - Port Gellhorn", contea = "fuori", gang = "Criminali", x = -6336.4, y = 3281.0, z = 5.8 },
    { nome = "Criminali - Ocean Beach", contea = "dentro", gang = "Criminali", x = 1811.2, y = 608.1, z = 4.5 },
    { nome = "Criminali - Kelly County", contea = "fuori", gang = "Criminali", x = -3382.0, y = 2816.4, z = 17.2 },
    { nome = "Criminali - Vice City", contea = "dentro", gang = "Criminali", x = 119.1, y = 358.2, z = 7.4 },
    { nome = "Criminali - Mariana County 2", contea = "fuori", gang = "Criminali", x = -4949.4, y = -2548.4, z = 3.9 },
    { nome = "Criminali - Key Lento", contea = "fuori", gang = "Criminali", x = -2460.4, y = -5981.4, z = 4.4 },
    { nome = "Criminali - Lummox County", contea = "fuori", gang = "Criminali", x = -3889.9, y = 8591.3, z = 7.2 },
    { nome = "Criminali - Ambrosia", contea = "fuori", gang = "Criminali", x = -4716.5, y = 4152.2, z = 44.1 },
    { nome = "Criminali - La Perle", contea = "dentro", gang = "Criminali", r = 40, x = -1071.0, y = 1258.6, z = 5.5 },
    { nome = "Criminali - Waning Sands", contea = "fuori", gang = "Criminali", x = -1147.3, y = 5339.5, z = 39.4 },
    { nome = "Criminali - Hamlet", contea = "fuori", gang = "Criminali", x = -2945.1, y = -2656.4, z = 9.5 },
    { nome = "Guardia Brothers - Salton", contea = "dentro", gang = "Guardia Brothers", x = -1422.4, y = 182.5, z = 3.7 },
    { nome = "Guardia Brothers - Little Cuba", contea = "dentro", gang = "Guardia Brothers", x = -1134.3, y = 388.7, z = 5.5 },
    { nome = "Guardia Brothers - Rockridge", contea = "dentro", gang = "Guardia Brothers", x = -1541.5, y = 579.4, z = 4.0 },
    { nome = "Final Chapter - Ambrosia 1", contea = "fuori", gang = "Final Chapter", x = -2776.9, y = 4067.6, z = 22.7 },
    { nome = "Final Chapter - Ambrosia 2", contea = "fuori", gang = "Final Chapter", x = -3023.2, y = 3966.3, z = 25.4 },
    { nome = "Final Chapter - Leonard County", contea = "fuori", gang = "Final Chapter", x = -1200.6, y = 3728.3, z = 35.4 },
    { nome = "Final Chapter - Ambrosia 3", contea = "fuori", gang = "Final Chapter", x = -2019.2, y = 3915.8, z = 25.0 },
    { nome = "Kingfishers - Mariana County 1", contea = "fuori", gang = "Kingfishers", x = -3478.9, y = -4494.4, z = 3.0 },
    { nome = "Kingfishers - Mariana County 2", contea = "fuori", gang = "Kingfishers", x = -3016.7, y = -4114.4, z = 3.0 },
    { nome = "Kingfishers - Mariana County 3", contea = "fuori", gang = "Kingfishers", x = -4504.7, y = -4432.5, z = 4.4 },
    { nome = "Kolt & Associates - Port Gellhorn 1", contea = "fuori", gang = "Kolt & Associates", x = -6864.4, y = 3957.7, z = 7.1 },
    { nome = "Kolt & Associates - Port Gellhorn 2", contea = "fuori", gang = "Kolt & Associates", x = -6388.3, y = 3216.2, z = 5.6 },
    { nome = "Kolt & Associates - Port Gellhorn 3", contea = "fuori", gang = "Kolt & Associates", x = -6556.0, y = 4333.9, z = 4.1 },
    { nome = "Kolt & Associates - Port Gellhorn 4", contea = "fuori", gang = "Kolt & Associates", x = -6359.2, y = 4321.4, z = 13.3 },
    { nome = "Kolt & Associates - Port Gellhorn 5", contea = "fuori", gang = "Kolt & Associates", x = -6500.5, y = 3558.1, z = 6.0 },
    { nome = "Polilla Negra - Mariana County", contea = "fuori", gang = "Polilla Negra", x = -4576.4, y = -2931.8, z = 8.0 },
    { nome = "Polilla Negra - Watson Bay", contea = "fuori", gang = "Polilla Negra", x = -5355.7, y = -3131.7, z = 4.0 },
    { nome = "M7 - Hamlet", contea = "dentro", gang = "M7", x = -2482.5, y = -3408.0, z = 12.5 },
    { nome = "M7 - Lummox County", contea = "fuori", gang = "M7", x = -1383.7, y = 7131.3, z = 39.3 },
    { nome = "PTT Youngin - Southside 1", contea = "dentro", gang = "PTT Youngin", x = -1719.9, y = -2156.7, z = 7.5 },
    { nome = "PTT Youngin - Southside 2", contea = "dentro", gang = "PTT Youngin", x = -1711.7, y = -1814.1, z = 5.8, via = true },
    { nome = "PTT Youngin - Southside 3", contea = "dentro", gang = "PTT Youngin", x = -1692.5, y = -1956.0, z = 5.5 },
    { nome = "San4San - La Perle 1", contea = "dentro", gang = "San4San", r = 40, x = -1270.5, y = 1205.5, z = 5.5 },
    { nome = "San4San - La Perle 2", contea = "dentro", gang = "San4San", r = 40, x = -789.1, y = 1708.7, z = 5.5 },
    { nome = "San4San - Stockyard", contea = "dentro", gang = "San4San", x = -397.5, y = 1923.4, z = 2.5 },
    { nome = "San4San - Rockridge", contea = "dentro", gang = "San4San", x = -1339.7, y = 702.4, z = 4.0 },
    { nome = "San4San - La Perle 3", contea = "dentro", gang = "San4San", r = 40, x = -1001.4, y = 1488.9, z = 5.5 },
}


-- refurtiva: oggetti illegali del gioco (catalogo di Kerosene) e il loro valore in dollari per pezzo
-- (valore del gioco per pezzo; gli stupefacenti del 22/12 valevano tre quarti di oggi: cocaina 1200, Purple Drank 150)
-- Quello che sta nei borsoni (elenco di GarageDevBuild, TRUNK_COMMODITIES) e il resto di "Contraband & Cash".
-- Regola trovata il 30/12 coi prezzi base dei dati del gioco (raccolta pubblica gta6-runtime-hashes, commodities.tsv): droghe 10%, gioielli 35%, banconote
-- segnate 18%. Torna con tutte le foto dell'utente (prezzi visti), anche con 14 banconote miste = 6.300. Contanti, oro, champagne e acido in bustina non hanno
-- un prezzo base: vale il prezzo di vendita dei dati, non provato in gioco. Piu' indietro nella storia il gioco paga meno (cocaina 400, poi 1.200).
-- prezzi visti in gioco: pillole 1.050, ecstasy 1.300 (6 = 7.800, foto dell'utente, 28/12), erba 600 (2 = 1.200, foto, 28/12), funghetti 600 (3 = 1.800, foto, 29/12), anabolizzanti 900 e gioielli 90 (foto, 28/12), gioielli preziosi 210 (8 = 1.680, foto, 29/12), cocaina 1.600 (6 = 9.600, foto, 29/12), purple drank 200 (2 = 400, foto, 25/12)
local REFURTIVA = {
    [0x1447376B] = 750, [0xAFE9DBAA] = 20, [0xB86E6A13] = 900, [0x0C464432] = 10000, [0x1E04E7AF] = 10000,
    [0xB09043FB] = 300, [0xCD1039BD] = 250, [0x700874C8] = 400, [0x661B9048] = 200, [0xE60D02F5] = 1600,
    [0x446B2FFD] = 1100, [0xED5FEE9F] = 1300, [0xB6FB86ED] = 250, [0xC4068DE5] = 800, [0x0E75D177] = 900,
    [0x20B875FC] = 3600, [0x38AA25DF] = 1800, [0x4D394EFD] = 360, [0xFAEF2A6A] = 180, [0xF7E34C21] = 80,
    [0x8F9D8CFA] = 1050, -- sacchi di pillole: 6 valgono $6.300 nel gioco (foto dell'utente, 2026-12-27; prima una stima, 100)
    [0x2344AD8C] = 200, [0xF60E30DB] = 25, [0xD298FD10] = 1200,
    [0xBEFB879F] = 600, -- erba: 2 valgono $1.200 nel gioco (foto dell'utente, 2026-12-28; prima una stima, 250)
    [0x849EFA14] = 600, -- funghetti: 3 valgono $1.800 nel gioco (foto dell'utente, 2026-12-29; prima una stima, 120)
    [0xF0C21B48] = 210, -- gioielli preziosi: 12 valgono $2.520 nel gioco (visto il 2026-12-23)
    [0x961EDE90] = 90, [0xC7E59BAC] = 1050, [0xB705AF17] = 210, [0x8F07F1C7] = 50, -- altri gioielli, gemme, imitazioni
}
-- quanti pezzi di un oggetto ha il giocatore: INVENTORY_ITEM_COUNT_WITH_ITEMID, per id perche' VISE non ne ha il nome.
-- Verificata in gioco il 2026-12-22. NON usare _INVENTORY_GET_ITEM_QUANTITY_IN_PATHSET: con un contenitore che il gioco
-- non conosce risponde il massimo che puoi portare (99, 10, 1), non quello che hai.
local CONTA_ID = "0x0368842118780FA2"

local XP_GRADO = { 0, 3, 8, 15, 25 } -- operazioni riuscite per ogni grado
local PERCENTUALE = { 20, 30, 40, 50, 60 }
local TETTO_PAGA = 20000 -- paga massima per operazione, a qualunque grado, sommando tutte le consegne

local WALLET = 0x96F2DE61
local TASCA_MAX = 20000 -- contanti che un personaggio puo' avere in tasca: sopra, i negozi rifiutano gli acquisti

---------------------------------------------------------------- base

local function log(t: string)
    pcall(vise.log, "assalto: " .. t)
end

local function call(name: string, sig: string, ...): (boolean, any, any, any)
    return Nativi.prova(name, sig, ...)
end

-- Una riga nel log prima della prima chiamata di ogni tipo delicato (elenchi, creare, togliere, dare ordini), per modulo: se il gioco si
-- blocca li', l'ultima riga dice quale
do
    local DELICATE, dette = {}, {}
    for _, nome in { "ITEMSETS::CREATE_ITEMSET", "ENTITY::_GET_ENTITIES_NEAR_POINT", "ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET",
        "MISC::_GET_PED_FROM_INDEXED_ITEM", "MISC::_GET_VEHICLE_FROM_INDEXED_ITEM", "ITEMSETS::DESTROY_ITEMSET", "PED::GET_PED_NEARBY_PEDS", "PED::GET_PED_NEARBY_VEHICLES", "OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "OBJECT::DELETE_OBJECT",
        "VISE::_CREATE_VEHICLE", "VISE::_CREATE_PED", "VISE::_CREATE_OBJECT", "VEHICLE::DELETE_VEHICLE", "PED::DELETE_PED", "ENTITY::DELETE_ENTITY",
        "ENTITY::_DELETE_ENTITY_DEFERRED", "PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", "PATH::GET_SAFE_COORD_FOR_PED",
        "PED::SET_PED_INTO_VEHICLE", "PED::_WARP_PED_OUT_OF_VEHICLE", "VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH", "VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE",
        "TASK::TASK_VEHICLE_DRIVE_TO_COORD", "TASK::TASK_ENTER_VEHICLE", "TASK::TASK_LEAVE_ANY_VEHICLE", "TASK::TASK_COMBAT_PED", "TASK::TASK_GO_TO_COORD_ANY_MEANS",
        "ENTITY::ATTACH_ENTITY_TO_ENTITY", "PED::GET_PED_BONE_INDEX", "INTERIOR::GET_INTERIOR_FROM_ENTITY", "INTERIOR::IS_VALID_INTERIOR",
        "ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY", "PED::GET_PED_COMBAT_MOVEMENT", "WEAPON::GET_CURRENT_PED_WEAPON",
        "WEAPON::GET_BEST_PED_WEAPON", "WEAPON::SET_CURRENT_PED_WEAPON", "WEAPON::_GIVE_WEAPON_COLLECTION_TO_PED" } do
        DELICATE[nome] = true
    end
    Cassone.annuncia = function(chi: string, nome: string)
        if DELICATE[nome] and not dette[chi .. nome] then
            dette[chi .. nome] = true
            log(chi .. ": prima chiamata di " .. nome)
        end
    end
end

local function valid(h: any): boolean
    return type(h) == "string" and vise.native.handle_valid(h) == true
end

local function esiste(h: any): boolean
    if not valid(h) then
        return false
    end
    local ok, s = call("ENTITY::DOES_ENTITY_EXIST", "h->b", h)
    return ok and s == true
end

local function me(): string?
    local ok, p = call("PLAYER::PLAYER_PED_ID", "->h")
    return if ok and valid(p) then p else nil
end

local function pos(h: string): (number?, number?, number?)
    local ok, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
    if ok and type(x) == "number" then
        return x, y, z
    end
    return nil
end

local function dist(x1: number, y1: number, x2: number, y2: number): number
    return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end

local function morto(h: string): boolean
    local ok, d = call("ENTITY::IS_ENTITY_DEAD", "h->b", h)
    return not ok or d == true
end

local function avviso(titolo: string, testo: string)
    log(titolo .. ": " .. testo)
    pcall(function()
        GameUI.notice("tip", titolo, testo, { seconds = 7 } :: any)
    end)
end

---------------------------------------------------------------- dati salvati

local D = vise.storage.get("assalto")
if type(D) ~= "table" then
    D = {}
end
Stato.inizia(log, INTRO_PRONTA)
Stato.prima_copia(D) -- prima di qualsiasi modifica
D.ops = D.ops or 0
D.da_pagare = D.da_pagare or 0
D.pagato = D.pagato or {} -- [item] = quantita' gia' pagata (per non pagare due volte lo stesso oggetto)
D.covi = D.covi or {}
D.gesto = nil -- animazione della consegna, tolta
D.tipi = D.tipi or {} -- [nome covo] = tipo visto

-- lingua: sempre quella del gioco (deciso il 27/12), riletta due volte al secondo. LOCALIZATION::GET_CURRENT_LANGUAGE da' il joaat della sigla: "it" e "de" visti
-- in gioco; delle altre si accettano tutte le forme note. Una lingua che non c'e' = inglese. I testi: assalto_testi (it, en), gli altri uno per file
local okTESTI, TESTI = pcall(require, "@/assalto_testi")
if not okTESTI or type(TESTI) ~= "table" then
    TESTI = { it = {}, en = {} }
    log("testi non caricati: " .. tostring(TESTI))
end
for _, l in { "es", "fr", "de", "pt" } do
    local ok, t = pcall(require, "@/assalto_testi_" .. l)
    if ok and type(t) == "table" then
        TESTI[l] = t
    else
        log("testi non caricati, " .. l .. " (uso l'inglese): " .. tostring(t))
    end
end
if not TESTI[D.lingua] then -- fin quando il gioco non risponde
    D.lingua = "en"
end
-- $25.000 in italiano, $25,000 in inglese
local function soldi(n: number): string
    local s = tostring(math.floor(n + 0.5))
    local nuovo = if D.lingua == "en" then "%1,%2" else "%1.%2"
    while true do
        local t, k = string.gsub(s, "^(%d+)(%d%d%d)", nuovo)
        s = t
        if k == 0 then
            break
        end
    end
    return "$" .. s
end
local aggiorna_menu: () -> () -- definita col menu
local lingua_dal_gioco: () -> ()
do -- in un blocco: il file e' vicino al limite di 200 local
    local sigle = { it = { "it", "it-it", "it_it", "italian" }, en = { "en", "en-us", "en-gb", "en_us", "en_gb", "us", "american", "english" },
        es = { "es", "es-es", "es_es", "es-mx", "es_mx", "es-419", "mx", "spanish", "mexican" }, fr = { "fr", "fr-fr", "fr_fr", "french" },
        de = { "de", "de-de", "de_de", "german" }, pt = { "pt", "pt-br", "pt_br", "pt-pt", "br", "portuguese", "brazilian" } }
    local lingue: { [number]: string } = {} -- [joaat della sigla] = lingua
    for l, tutte in sigle do
        for _, s in tutte do
            lingue[vise.joaat(s) % 4294967296] = l
        end
    end
    local sigla: number? = nil -- l'ultima letta
    function lingua_dal_gioco()
        local okl, l = call("LOCALIZATION::GET_CURRENT_LANGUAGE", "->i32")
        if okl and type(l) == "number" and l ~= sigla then
            sigla = l
            local nuova = lingue[l % 4294967296]
            if not nuova then
                log("lingua del gioco sconosciuta, uso l'inglese: " .. l)
            end
            D.lingua = if nuova and TESTI[nuova] then nuova else "en"
            vise.storage.set("assalto", D)
            log("lingua del gioco: " .. l .. " -> " .. D.lingua)
            aggiorna_menu()
        end
    end
end
local T: (string, ...any) -> string
local function nome_grado(g: number): string
    local l = TESTI[D.lingua].gradi or TESTI.en.gradi or TESTI.it.gradi
    return l[g] or tostring(g)
end
-- il nome mostrato di un covo (i covi del gioco hanno nomi fissi in italiano, usati anche come chiave nei dati)
local function nome_di(c: any): string
    if c.scoperto and c.tipo then
        return T("tipo_" .. c.tipo) .. (if (c.n or 1) > 1 then " " .. c.n else "")
    elseif c.mio then
        return T("covo_mio", c.n or 0)
    elseif c.gang == "Criminali" then
        return T("gang_criminali") .. string.sub(c.nome, #"Criminali" + 1)
    end
    return c.nome
end
function T(chiave: string, ...): string
    local t = TESTI[D.lingua][chiave] or TESTI.en[chiave] or TESTI.it[chiave] or chiave
    if select("#", ...) > 0 then
        return string.format(t, ...)
    end
    return t
end
D.giorni = D.giorni or 0 -- giorni di gioco passati (contati a ogni mezzanotte)
D.fatti = D.fatti or {} -- [nome covo] = { g = giorno, come = "ripulito" | "vuoto" }
local RIAPRE = 3 -- giorni di gioco prima che la gang torni (stima: il gioco non lo dice)

-- nil = covo attivo; altrimenti come e' finito e fra quanti giorni dovrebbe tornare la gang
local function stato_covo(c: any): (string?, number)
    local f = D.fatti[c.nome]
    if f == nil then
        return nil, 0
    end
    local resta = RIAPRE - (D.giorni - f.g)
    if resta <= 0 then
        D.fatti[c.nome] = nil
        return nil, 0
    end
    return f.come, resta
end

local function segna(c: any, come: string)
    D.fatti[c.nome] = { g = D.giorni, come = come }
    Stato.nel_giro(D, c.nome) -- anche vuoto: se no, un covo sempre vuoto tornerebbe prima di tutti gli altri
    Stato.tieni(D) -- subito anche nella partita
    vise.storage.set("assalto", D)
    log("covo " .. c.nome .. ": " .. come)
end
for _, c in COVI do
    c.tipo = D.tipi[c.nome]
end
Stato.covi = COVI
Stato.migra(D)
local function salva(): boolean
    Stato.tieni(D)
    return vise.storage.set("assalto", D) == true
end

local function grado(): number
    local g = 1
    for i, soglia in XP_GRADO do
        if D.ops >= soglia then
            g = i
        end
    end
    return g
end

local function tutti_i_covi(): { any }
    local l = {}
    for _, c in COVI do
        if not c.via then
            table.insert(l, c)
        end
    end
    for _, c in D.covi do
        table.insert(l, c)
    end
    return l
end

---------------------------------------------------------------- tenuta (spogliatoio)

local miei_vestiti: { [string]: number } = {} -- [personaggio] = collezione dei suoi vestiti, per tornare com'era
if type(D.tenute) ~= "table" then -- [personaggio] = true: chi ha la tenuta addosso, Jason e Lucia ognuno per se'
    -- dati di prima: qualcuno ce l'aveva, ma non c'e' scritto chi ("?")
    D.tenute = if vise.storage.get("assalto_tenuta") == true then { ["?"] = true } else {}
    D.tenuta = nil
    if salva() then
        vise.storage.set("assalto_tenuta", false)
    end
end
local chi_ora: string? = nil -- chi stai usando adesso (letto a ogni giro)
local ped_ora: string? = nil
local in_tenuta = false -- chi stai usando adesso ha la tenuta
local function segna_tenuta(chi: string, si: boolean)
    D.tenute[chi] = if si then true else nil
    if chi == chi_ora then
        in_tenuta = si
    end
    salva()
end

-- chi stai usando (Jason o Lucia); nil se non si legge
local function personaggio(p: string): string?
    local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", p)
    local t = if ok and m ~= nil then string.lower(tostring(m)) else ""
    return if string.find(t, "[1-9a-f]", if string.sub(t, 1, 2) == "0x" then 3 else 1) then t else nil -- "0x0" e 0: non letto
end

local function chi_passo(p: string)
    local chi = personaggio(p)
    if chi == nil and p == ped_ora then
        return -- illeggibile per un attimo: sei ancora tu
    end
    ped_ora, chi_ora = p, chi
    if chi and D.tenute["?"] then
        D.tenute["?"], D.tenute[chi] = nil, true
        salva()
    end
    in_tenuta = chi ~= nil and D.tenute[chi] == true
end

local vestire: any = nil -- { coll, chi, req, t, cosa = "tenuta" | "miei" }
local function collezione_di(p: string): number?
    local ok, coll = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if not ok or type(coll) ~= "number" then
        return nil
    end
    local okc, copied = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", p, coll)
    if okc and copied == true then
        return coll
    end
    call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", coll)
    return nil
end

-- vestizione in due passi (come Leonida Patrol, provato in gioco): VISE::_LOAD_OUTFIT_COLLECTION carica i vestiti,
-- poi a richiesta pronta INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED li mette addosso

local introduzione: any = {} -- passo, da_capo, aiuta, chiedi_zero, via, aperti, covi, permette, ordinato: sono piu' sotto, dopo il menu

-- mette un capo della tenuta nella collezione; torna se il gioco l'ha preso, e in quale modo
local function aggiungi_capo(coll: number, k: any): (boolean, number)
    for _, modo in { k[2], k[4] } do
        local ok, si = call(NATIVE_KIT_IN_COLLECTION, "i32,u64->b", coll, string.format("0x%08X%08X", modo, k[1]))
        if ok and si == true then
            return true, modo
        end
    end
    return false, k[2]
end

-- Quando l'armatura arriva a zero il gioco toglie il giubbotto: qui si scrive solo nel log, che cosa segna l'armatura e che cosa resta
-- addosso. Rimetterlo vorrebbe dire armatura gratis: e' il giubbotto stesso a darla (150 su 150, provato dagli autori di Kerosene)
local giubbotto: any = { t = 0 } -- { t, chi, prima, conta = secondi prima di guardare i vestiti }
local function giubbotto_passo(p: string, dt: number)
    local g = giubbotto
    g.t += dt
    if not in_tenuta or vestire then
        g.chi, g.prima, g.conta = nil, nil, nil
        return
    end
    if g.t < 0.5 then
        return
    end
    local passati = g.t
    g.t = 0
    if g.chi ~= chi_ora then
        g.chi, g.prima, g.conta = chi_ora, nil, nil
    end
    local ok, ora = call("PED::_GET_PED_ARMOUR_ON_BODY_PART", "h,i32->f32", p, 1)
    if not ok or type(ora) ~= "number" then
        return
    end
    if g.prima == nil then
        log(string.format("tenuta: armatura %.0f", ora))
    elseif g.prima > 0 and ora <= 0 then
        g.conta = 2 -- il tempo che il gioco lo tolga
    elseif ora > 0 then
        g.conta = nil
    end
    g.prima = ora
    if not g.conta then
        return
    end
    g.conta -= passati
    if g.conta > 0 then
        return
    end
    g.conta = nil
    local coll, addosso = collezione_di(p), {}
    if not coll then
        log("tenuta: armatura a zero, vestiti non leggibili")
        return
    end
    for i = 0, 299 do
        local okc, s = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", coll, i)
        local cifre = if okc and s ~= nil then string.upper((string.gsub(tostring(s), "^0[xX]", ""))) else ""
        local capo = tonumber(string.sub(string.rep("0", 16 - #cifre) .. cifre, 9), 16)
        if not capo or capo == 0 then
            break
        end
        addosso[capo] = true
    end
    call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", coll)
    local si, no = {}, {}
    for _, k in TENUTA do
        table.insert(if addosso[k[1]] then si else no, string.format("%08X", k[1]))
    end
    log("tenuta: armatura a zero; addosso " .. table.concat(si, " ") .. "; mancano " .. (if #no > 0 then table.concat(no, " ") else "nessuno"))
end

local function carica(coll: number, cosa: string, chi: string): boolean
    local okl, preso = call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", coll)
    if okl and preso == true then
        vestire = { coll = coll, chi = chi, req = nil, t = 0, cosa = cosa }
        return true
    end
    log("vestiti " .. cosa .. " rifiutati: " .. tostring(preso))
    return false
end

local function vestizione_passo(p: string, dt: number)
    local v = vestire
    if v == nil then
        return
    end
    v.t += dt
    local chi = personaggio(p)
    if chi and chi ~= v.chi then -- i vestiti di uno non vanno mai addosso all'altro
        vestire = nil
        if v.cosa == "tenuta" and miei_vestiti[v.chi] then -- la copia si rifara' la prossima volta, se allora non avra' gia' la divisa addosso
            giubbotto.armadio.tieni(v.chi, miei_vestiti[v.chi])
            miei_vestiti[v.chi] = nil
        end
        log("vestiti " .. v.cosa .. " non messi: hai cambiato personaggio")
        return
    elseif chi == nil and v.t <= 10 then
        return
    end
    local ok, fatto = pcall(function(): boolean
        if chi == nil then
            return false
        end
        local req = v.req or Nativi.chiama("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", v.coll)
        v.req = req
        if not Nativi.chiama("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", req) then
            return false
        end
        Nativi.chiama("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", p, req, false)
        return true
    end)
    if ok and not fatto and v.t <= 10 then
        return
    end
    vestire = nil
    if not (ok and fatto) then
        log("vestiti " .. v.cosa .. " non messi: " .. (if ok then "tempo scaduto" else tostring(fatto)))
        avviso(T("t_spogliatoio"), T("vestiti_non_messi"))
        return
    end
    log(string.format("vestiti %s addosso dopo %.1f s", v.cosa, v.t))
    giubbotto.armadio.scatta = v.cosa
    if v.cosa == "tenuta" then
        segna_tenuta(v.chi, true)
        local C = introduzione.ordinato()
        if D.intro.fase == "prova" and D.inc.stato == "attesa" or introduzione.richiama() then -- si riprova tra qualche ora
            D.visti.richiama = true
            avviso(T("t_spogliatoio"), T("richiama"))
            return
        end
        avviso(T("t_spogliatoio"), if C and introduzione.aperti() ~= "tutti" then T("tenuta_ordine", nome_di(C))
            else T(if introduzione.senza_ordine() then "senza_ordine" else "tenuta_su"))
    else
        segna_tenuta(v.chi, false)
        giubbotto.armadio.tieni(v.chi, v.coll)
        miei_vestiti[v.chi] = nil
        avviso(T("t_spogliatoio"), T("tenuta_giu"))
    end
end

local function metti_tenuta(p: string)
    if vestire then
        return
    end
    local chi = chi_ora
    if chi and miei_vestiti[chi] == nil then
        miei_vestiti[chi] = giubbotto.armadio.riprendi(p, chi) or collezione_di(p) :: any
    end
    local coll = if chi then collezione_di(p) else nil
    if not chi or not coll or not miei_vestiti[chi] then
        avviso(T("t_spogliatoio"), T("no_copia"))
        return
    end
    giubbotto.armadio.prima(p, chi)
    -- prima una prova a parte: i tuoi vestiti si tolgono solo se il gioco accetta il capo che li sostituisce,
    -- altrimenti la tua camicia spunta da sotto (o resti senza)
    local okp, prova = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if okp and type(prova) == "number" then
        for _, k in TENUTA do
            for _, etichetta in if aggiungi_capo(prova, k) then k[3] or {} else {} do
                for _ = 1, 10 do -- un capo per chiamata, finche' ce n'e'
                    local okt, tolto = call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG", "i32,u32->b", coll, vise.joaat(etichetta))
                    if not okt or tolto ~= true then
                        break
                    end
                    log("tenuta: tolto un tuo capo (" .. etichetta .. ")")
                end
            end
        end
        call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", prova)
    end
    local n = 0
    for _, k in TENUTA do
        local si, modo = aggiungi_capo(coll, k)
        log(string.format("tenuta: capo %08X (%08X) %s", k[1], modo, tostring(si)))
        if si then
            n += 1
        end
    end
    log(string.format("tenuta: %d capi su %d nella collezione", n, #TENUTA))
    carica(coll, "tenuta", chi)
end

local function togli_tenuta()
    local chi = chi_ora
    if vestire or not chi then
        return
    end
    if miei_vestiti[chi] and carica(miei_vestiti[chi], "miei", chi) then
        return
    end
    avviso(T("t_spogliatoio"), T("no_miei"))
    segna_tenuta(chi, false)
end

-- Il gioco tiene un completo salvato di ogni personaggio, a parte da quello che ha addosso, e al risveglio lo riveste con quello. Con la tenuta
-- ci resta la divisa: tolta dalla mod, tornava dopo aver dormito (visto dall'utente il 27/12). Qui, coi vestiti suoi di nuovo addosso:
--   se il completo salvato e' la divisa, ci si rimettono i vestiti suoi (la copia fatta prima della tenuta, mai quello che ha addosso: a letto e' svestito);
--   se si ritrova la divisa addosso senza averla messa lui, si rivestono i suoi, al massimo tre volte.
-- Un completo salvato che non e' la divisa non si tocca. Le funzioni sono quelle che usa hotcoffee.luau
do
    -- mie = [personaggio] = collezione dei suoi vestiti, da quando ha tolto la tenuta; com_era = { nome, gia }: il completo salvato prima della tenuta
    local A: any = { t = 0, mie = {}, volte = {}, com_era = {}, scatta = nil }
    giubbotto.armadio = A
    local SOLITO = 0x9D26590D -- il completo salvato, quando nessuno e' scelto
    local DIVISA = 5 -- capi della tenuta, su 8: con meno non e' la nostra (il giubbotto puo' mancare)
    local OGNI, VOLTE = 5, 3
    local fuori, capi = buffer.create(32), {}
    for _, k in TENUTA do
        capi[k[1]] = true
    end
    -- quanti capi della tenuta, e quanti in tutto; nil = non si legge
    local function conta(coll: any): (number?, number)
        if type(coll) ~= "number" or coll % 65536 == 0xFFFF then
            return nil, 0
        end
        buffer.fill(fuori, 0, 0)
        local ok, c_e = call("MISC::_GET_ELEMENTS_OF_OUTFIT", "i32,buf,i32->b", coll, fuori, 1)
        local addr = buffer.readu32(fuori, 4) * 4294967296 + buffer.readu32(fuori, 0)
        if not ok or c_e ~= true or addr < 65536 then
            return nil, 0
        end
        local testa = vise.memory.read(addr, 16)
        local n = if testa then buffer.readu32(testa, 8) else 0
        local dati = if n >= 1 and n <= 64 then vise.memory.read(addr + 0x28, n * 8) else nil
        if not dati then
            return nil, 0
        end
        local divisa, tutti, maglia, calzoni = 0, 0, false, false
        for i = 0, n - 1 do
            local k = buffer.readu32(dati, i * 8)
            tutti += if k ~= 0 then 1 else 0
            divisa += if capi[k] then 1 else 0
            maglia, calzoni = maglia or k == TENUTA[1][1], calzoni or k == TENUTA[2][1]
        end
        return if maglia and calzoni then math.max(divisa, DIVISA) else divisa, tutti -- finita l'armatura le protezioni possono mancare
    end
    -- il completo salvato di chi stai usando: personaggio, nome, maniglia
    local function salvato(p: string): (number?, number, number?)
        local ok, pc = call("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX", "h->h", p)
        if not ok or type(pc) ~= "string" or not vise.native.handle_valid(pc) then
            return nil, 0, nil
        end
        local okn, ch = call("PERSCHAR::_GET_PERSCHAR_INFO_HASH", "h->i32", pc)
        if not okn or type(ch) ~= "number" or ch == 0 then
            return nil, 0, nil
        end
        ch = ch % 4294967296
        local okc, c = call("PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH", "u32,b->i32", ch, false)
        local nome = if okc and type(c) == "number" and c ~= 0 then c % 4294967296 else SOLITO
        local okm, m = call("PERSCHAR::_GET_HANDLE_OF_PERSCHAR_OUTFIT", "u32,u32->u32", ch, nome)
        return ch, nome, if okm and type(m) == "number" and m % 65536 ~= 0xFFFF then m else nil
    end
    local function lascia(chi: string)
        if A.mie[chi] then
            call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", A.mie[chi])
        end
        A.mie[chi], A.volte[chi] = nil, nil
    end
    local function addosso(p: string): (number?, number)
        local coll = collezione_di(p)
        if not coll then
            return nil, 0
        end
        local d, n = conta(coll)
        call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", coll)
        return d, n
    end
    -- i vestiti suoi appena rimessi: la copia si tiene
    function A.tieni(chi: string, coll: number)
        if A.mie[chi] ~= coll then
            lascia(chi)
            A.mie[chi], A.volte[chi] = coll, { rivesti = 0, scrivi = 0 }
        end
    end
    -- mette la tenuta con la divisa gia' addosso, tornata da sola: i vestiti suoi sono quelli di prima
    function A.riprendi(p: string, chi: string): number?
        local mie = A.mie[chi]
        if not mie then
            return nil
        elseif (addosso(p) or 0) >= DIVISA and (conta(mie) or DIVISA) < DIVISA then
            A.mie[chi], A.volte[chi] = nil, nil
            log("armadio: aveva gia' la divisa addosso, i vestiti suoi restano quelli di prima")
            return mie
        end
        lascia(chi)
        return nil
    end
    function A.scorda()
        A.mie, A.volte, A.com_era, A.scatta, A.t = {}, {}, {}, nil, 0
    end
    -- sta per mettere la tenuta: un completo con un nome che aveva gia' la divisa l'ha voluto lui, e non si tocca
    function A.prima(p: string, chi: string)
        local _, nome, m = salvato(p)
        local era = A.com_era[chi]
        if era and era.nome == nome and not era.gia then -- la divisa che c'e' adesso ce l'ha lasciata la tenuta di prima
            return
        end
        A.com_era[chi] = { nome = nome, gia = (conta(m) or 0) >= DIVISA }
    end
    local function passo(p: string, dt: number, libero: boolean)
        local chi = chi_ora
        if vestire or not chi then
            A.t = 1
            return
        end
        A.t -= dt
        if A.t > 0 then
            return
        end
        A.t = OGNI
        local mie, volte = A.mie[chi], A.volte[chi]
        if not A.scatta and (in_tenuta or not mie) then
            return
        end
        local okf, filmato = call("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b")
        if not libero or (okf and filmato == true) or morto(p) then
            return
        end
        local ch, nome, m = salvato(p)
        local s, tutti = conta(m)
        if A.scatta then -- per il log: che cosa ha salvato il gioco
            log(string.format("armadio: vestiti %s: completo salvato %08X, %s capi della divisa su %d", A.scatta, nome, tostring(s or "non letto:"), tutti))
            A.scatta = nil
        end
        if in_tenuta or not mie then
            return
        end
        local d, n = addosso(p)
        if d and d >= DIVISA then
            if volte.rivesti < VOLTE and n > 0 and (conta(mie) or DIVISA) < DIVISA then
                volte.rivesti += 1
                log(string.format("armadio: la divisa e' tornata da sola (%d capi, completo salvato %08X con %s): rimetto i vestiti suoi, %d di %d",
                    d, nome, tostring(s or "non letto"), volte.rivesti, VOLTE))
                carica(mie, "miei", chi)
            end
        elseif d and ch and s and s >= DIVISA and volte.scrivi < VOLTE then
            local era = A.com_era[chi]
            if nome ~= SOLITO and not (era and era.nome == nome and not era.gia) then
                return
            end
            local suoi, quanti = conta(mie)
            if not suoi or suoi >= DIVISA or quanti == 0 then
                return
            end
            volte.scrivi += 1
            local ok, fatto = call("MISC::_COPY_OUTFIT_COLLECTION_TO_PERSCHAR_OUTFIT", "u32,u32,u32->b", ch, mie % 4294967296, nome)
            local dopo = conta(m)
            log(string.format("armadio: nel completo salvato %08X c'era la divisa: rimessi i vestiti suoi, %s, adesso %s capi della divisa", nome,
                if ok and fatto == true then "preso" else "RIFIUTATO", tostring(dopo or "non letto:")))
        end
    end
    function A.passo(p: string, dt: number, libero: boolean)
        local ok, err = pcall(passo, p, dt, libero)
        if not ok and A.errore ~= tostring(err) then
            A.errore = tostring(err)
            log("armadio: errore: " .. A.errore)
        end
    end
end

---------------------------------------------------------------- refurtiva

local function inventario(p: string): number?
    local ok, id = call("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED", "h->i32", p)
    return if ok and type(id) == "number" and id ~= 0 and id ~= -1 then id else nil
end

-- nil se il conteggio non si legge: NON e' zero (con uno zero falso la roba tua sembrerebbe refurtiva nuova)
local function quantita(inv: number, item: number): number?
    local ok, q = call(CONTA_ID, "i32,u32,b->i32", inv, item, false)
    return if ok and type(q) == "number" and q >= 0 and q < 1000000 then q else nil
end

-- valore della refurtiva nuova (non ancora pagata) che hai addosso; nil se la borsa non si legge tutta.
-- D.pagato si abbassa solo quando la consegna toglie davvero i pezzi (ritiro_passo), mai qui: chi usa o mette via roba sua non se la ritrova contata come nuova.
local function refurtiva_nuova(p: string): (number?, { [number]: number })
    local inv = inventario(p)
    local tot, nuove = 0, {}
    if not inv then
        return nil, nuove
    end
    for item, val in REFURTIVA do
        local q = quantita(inv, item)
        if q == nil then
            return nil, {}
        end
        local gia = D.pagato[tostring(item)] or 0
        if q > gia then
            nuove[item] = q - gia
            tot += (q - gia) * val
        end
    end
    return tot, nuove
end

local tick_tempo = 0 -- secondi da quando lo script gira
local op: any = nil -- l'operazione in corso: { covo, fase, nemici, ... }

-- all'inizio di un'operazione: quello che hai gia' addosso non conta (droga comprata, trovata o presa altrove)
-- ordinata: tranne la roba di un covo rimasta addosso da un assalto finito male (D.avanzo), al massimo quanta ce n'e' oltre alla sua
-- false se non si legge tutta: senza questa foto l'operazione non parte
local function foto_refurtiva(p: string, ordinata: boolean?): boolean
    local inv = inventario(p)
    if not inv then
        return false
    end
    local n, foto = 0, {}
    for item in REFURTIVA do
        local q = quantita(inv, item)
        if q == nil then
            return false
        end
        local k = tostring(item)
        local resta = if ordinata then math.min((D.avanzo or {})[k] or 0, math.max(0, q - (D.pagato[k] or 0))) else 0
        foto[k] = q - resta
        n += q - resta
    end
    D.pagato, D.minimi = foto, {}
    if not ordinata then
        D.avanzo = {}
    end
    salva()
    log("refurtiva gia' addosso all'inizio (non conta): " .. n .. " pezzi")
    return true
end

-- Il borsone in mano e' un oggetto a parte e il gioco non dice cosa c'e' dentro (provato il 2026-12-23: risulta vuoto):
-- si consegna quello a tracolla, poi si scambiano. Qui si guarda solo se ne hai uno in mano, per dirtelo
local function borsone_in_mano(p: string): string?
    local ok, h = call("PED::_GET_FIRST_ENTITY_PED_IS_CARRYING", "h->h", p)
    if not ok or not valid(h) or not esiste(h) then
        return nil
    end
    local okt, tipo = call("ENTITY::GET_ENTITY_TYPE", "h->i32", h)
    if not okt or tipo ~= 3 then
        return nil
    end
    local oki, inv = call("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_OBJECT", "h->i32", h)
    return if oki and type(inv) == "number" and inv ~= 0 and inv ~= -1 and inv ~= inventario(p) then h else nil
end

local function avviso_consegna(testo: string)
    avviso(T("t_consegna"), testo)
end

-- La consegna toglie davvero i pezzi pagati, uno alla volta (verificato in gioco il 2026-12-22 con un oggetto).
-- WEAPON::_REMOVE_WEAPON_FROM_PED_BY_GUID ha un nome da arma ma non controlla il tipo; le INVENTORY::_REMOVE_... si'
-- e rispondono 0. La rimozione e' in coda nel gioco: si aspetta che il conteggio scenda prima di chiedere la prossima.
-- Se non riesce, D.pagato ricorda i pezzi gia' pagati e non si pagano due volte.
local ritiro: any = nil -- { p, lista = { { item, n } }, prima, attesa, tolti, falliti }

local function togli_uno(p: string, inv: number, item: number, q: number): boolean
    local oks, posto = call("ITEMDATABASE::_ITEMDATABASE_GET_DEFAULT_ITEM_SLOT", "u32,u32,u32->u32", item, 0, 0)
    if not oks or type(posto) ~= "number" then
        return false
    end
    -- buffer larghi e azzerati: il primo e' il guid del contenitore, tutto zero = cerca ovunque
    local guid, scheda = buffer.create(256), buffer.create(256)
    local okg, si = call("INVENTORY::INVENTORY_GET_GUID_FROM_ITEMID", "i32,buf,u32,u32,buf->b", inv, buffer.create(256), item, posto, guid)
    if not okg or si ~= true then
        return false
    end
    -- la scheda deve dire lo stesso oggetto e una quantita' possibile, se no non si tocca niente.
    -- Con due borsoni ogni scheda ne ha solo una parte: finita una, la ricerca trova l'altra.
    local okc, letta = call("INVENTORY::INVENTORY_GET_INVENTORY_ITEM", "i32,buf,buf,b->b", inv, guid, scheda, false)
    if not okc or letta ~= true or buffer.readu32(scheda, 0x10) ~= item
        or buffer.readu32(scheda, 0x30) < 1 or buffer.readu32(scheda, 0x30) > q or buffer.readu32(scheda, 0x34) ~= 0 then
        return false
    end
    local okr, r = call("WEAPON::_REMOVE_WEAPON_FROM_PED_BY_GUID", "h,buf,u32->i32", p, guid, vise.joaat("used"))
    return okr and type(r) == "number" and r ~= 0
end

local function ritiro_passo(p: string, dt: number)
    local r = ritiro
    if not r then
        return
    end
    local voce = r.lista[1]
    local chi = personaggio(p)
    if voce and p == r.p and chi == nil and r.cieco < 6 then -- non so chi sei: aspetto un po'
        r.cieco += dt
        return
    end
    if chi then
        r.cieco = 0
    end
    if not voce or p ~= r.p or chi ~= r.chi then -- finito, oppure hai cambiato personaggio
        ritiro = nil
        local resto = r.falliti
        for _, v in r.lista do
            resto += v.n
        end
        if r.da_salvare then
            salva()
        end
        log(string.format("refurtiva tolta dalla borsa: %d pezzi, rimasti %d", r.tolti, resto))
        if resto > 0 then
            avviso_consegna(T("non_tolta", resto))
        end
        return
    end
    local inv = inventario(p)
    local q: any = if inv then quantita(inv, voce.item) else nil
    local letto = q ~= nil
    if r.prima and letto and q > r.prima then -- ne hai raccolti altri mentre aspettavo
        r.prima = q
    end
    if r.prima and letto and q < r.prima then -- sceso: contati
        local giu = math.min(r.prima - q, voce.n)
        voce.n -= giu
        r.tolti += giu
        -- non e' piu' nella borsa: se no il prossimo borsone con la stessa roba sembrerebbe gia' pagato.
        -- Uno solo, quello chiesto da noi: se posi il borsone a meta', il resto risulta ancora pagato
        local k = tostring(voce.item)
        D.pagato[k] = math.max(0, (D.pagato[k] or 0) - 1)
        Stato.tieni(D) -- pezzo tolto e conto abbassato finiscono nello stesso salvataggio
        r.da_salvare = true
        r.prima = nil
    elseif r.prima then
        r.attesa += dt
        if r.attesa < 6 then
            return
        end
        log(string.format("oggetto %08X: il gioco non lo toglie, resta nella borsa", voce.item))
        r.falliti += voce.n
        r.prima = nil
        table.remove(r.lista, 1)
        return
    end
    if voce.n <= 0 or (letto and q == 0) then -- finiti, o usati da te nel frattempo
        table.remove(r.lista, 1)
        return
    end
    if letto and togli_uno(p, inv :: number, voce.item, q) then
        r.prima, r.attesa = q, 0
        r.rifiuti = 0
        return
    end
    r.rifiuti += dt -- rifiutato: si riprova per poco
    if r.rifiuti >= 3 then
        log(string.format("oggetto %08X: rimozione rifiutata, resta nella borsa", voce.item))
        r.falliti += voce.n
        r.rifiuti = 0
        table.remove(r.lista, 1)
    end
end

-- un covo ripulito si puo' consegnare anche dopo aver chiuso il gioco: quello che serve resta nei dati
local function ricorda_op()
    D.op = if op and (op.fase == "pulito" or op.fase == "rientro")
        then { covo = op.covo.nome, chi = op.chi, pct = op.pct, pagata = op.pagata, consegnato = op.consegnato, sera = op.sera } else nil
    salva()
end

-- segna la paga di una consegna: percentuale della prima, tetto su tutta l'operazione. Torna il testo dell'avviso
local function registra(o: any, tot: number): string
    o.pct = o.pct or PERCENTUALE[grado()]
    local piena = math.floor(tot * o.pct / 100)
    local paga = math.max(0, math.min(piena, TETTO_PAGA - (o.pagata or 0))) -- mai sotto zero: prima il tetto era piu' alto
    o.pagata = (o.pagata or 0) + paga
    D.da_pagare += paga
    Baule.borsa(paga, o.consegnato == true)
    if not o.consegnato then -- riuscita: conta una volta sola, gia' da qui (se chiudi il gioco non la perdi)
        o.consegnato = true
        D.ops += 1
        introduzione.favori_t, introduzione.favori_detto = 0, nil
    end
    ricorda_op()
    return T("depositata", soldi(tot), o.pct, soldi(piena))
        .. (if paga < piena then T("tetto", soldi(TETTO_PAGA), soldi(paga)) else "")
end

-- si paga solo la refurtiva di un'operazione riuscita (covo ripulito), raccolta dopo l'inizio dell'operazione.
-- L'operazione resta aperta: puoi tornare con altri borsoni finche' non la concludi tu (app, menu o nuova operazione).
local partita_passo: () -> () -- definita sotto
-- due posti fissi (deciso dall'utente, 30/12): tenuta e paga nella roulotte, consegna nell'Impaler in officina
local function dove(chiave: string): string -- i testi che dicono dove portare la refurtiva
    return T(chiave, T("dove_taxi"))
end
local function deposita(p: string, senza_gesto: boolean?)
    partita_passo()
    local op = op or D.cred -- la roba rimasta indietro di un'operazione gia' chiusa si paga ancora
    if not (op and (op.fase == "pulito" or op.fase == "rientro")) then
        avviso_consegna(T("solo_operazioni"))
        return
    end
    if ritiro or Cassone.rottame.occupato() then
        avviso_consegna(T("consegna_in_corso"))
        return
    end
    op.chi = op.chi or personaggio(p)
    if op.chi == nil or personaggio(p) ~= op.chi then
        avviso_consegna(T("altro_personaggio"))
        return
    end
    local tot, nuove = refurtiva_nuova(p)
    if tot == nil then
        avviso_consegna(T("borsa_illeggibile"))
        return
    end
    local mano = borsone_in_mano(p)
    if tot <= 0 and mano then
        log("consegna: niente a tracolla, borsone in mano")
        avviso_consegna(T("scambia_borsone"))
        return
    end
    if tot <= 0 then
        log("consegna: niente di nuovo addosso")
        avviso_consegna(T("niente_refurtiva"))
        return
    end
    if not senza_gesto and Cassone.rottame.avvia(p) then -- Jason mette il borsone nel baule: si paga quando e' dentro (Cassone.consegna)
        return
    end
    local lista = {}
    for item, q in nuove do
        table.insert(lista, { item = item, n = q })
        D.pagato[tostring(item)] = (D.pagato[tostring(item)] or 0) + q
        log(string.format("consegnato oggetto %08X x%d", item, q))
    end
    introduzione.pagati(nuove, false)
    local testo = registra(op, tot)
    ritiro = { p = p, chi = op.chi, lista = lista, tolti = 0, falliti = 0, attesa = 0, rifiuti = 0, cieco = 0 }
    Cassone.dillo(testo)
    Baule.fatto(p)
end
function Cassone.dillo(testo: string)
    local poi = T("altro_borsone") -- mai "hai un borsone in mano": con uno solo, a tracolla, il gioco puo' dire che lo tiene in mano (28/12)
    if #testo + #poi > 255 then -- il gioco scarta in silenzio un avviso piu' lungo: due
        avviso_consegna(testo)
        avviso_consegna((string.gsub(poi, "^ +", "")))
    else
        avviso_consegna(testo .. poi)
    end
end
-- quanti pezzi di ogni refurtiva ha addosso; nil se non si legge tutto
function Cassone.leggi(p: string): { [number]: number }?
    local inv, l = inventario(p), {}
    if not inv then
        return nil
    end
    for item in REFURTIVA do
        local q = quantita(inv, item)
        if q == nil then
            return nil
        end
        l[item] = q
    end
    return l
end
-- Il borsone e' entrato nel baule: vale quello che manca a Jason, tolta la roba gia' sua o gia' pagata. Torna se si e' pagato qualcosa
function Cassone.consegna(p: string, prima: { [number]: number }, dopo: { [number]: number }): boolean
    local o = op or D.cred
    if not (o and (o.fase == "pulito" or o.fase == "rientro")) then
        return false
    end
    local tot, nuove = 0, {}
    for item, val in REFURTIVA do
        local k = tostring(item)
        local gia = D.pagato[k] or 0
        local n = math.max(0, prima[item] - gia) - math.max(0, dopo[item] - gia)
        if n > 0 then
            nuove[item] = n
            tot += n * val
            log(string.format("consegnato oggetto %08X x%d, nel baule", item, n))
        end
        if D.pagato[k] then -- la roba sua che era nel borsone se n'e' andata con quello
            D.pagato[k] = math.min(gia, dopo[item])
        end
    end
    if tot == 0 then
        return false
    end
    introduzione.pagati(nuove, false)
    Cassone.prima = true -- da scrivere a Hargrove
    Cassone.dillo(registra(o, tot))
    return true
end

-- i contanti che ha in tasca chi stai usando; nil se il gioco non risponde
local function tasca(): number?
    local ok, n = call("VISE::_ADD_CASH", "u32,i64->i64", WALLET, 0)
    return if ok and type(n) == "number" and n >= 0 then n else nil
end
-- l'unico posto che mette contanti in tasca (a chi stai usando): solo quelli che ci stanno. Torna quanti ne sono entrati, e se la
-- tasca era gia' piena; il resto lo tiene chi chiama. Saldo illeggibile = niente
local function dai_contanti(n: number): (number, boolean)
    local prima = tasca()
    if not prima then
        return 0, false
    end
    local entra = math.min(n, TASCA_MAX - prima)
    if entra <= 0 then
        return 0, true
    end
    local ok, dopo = call("VISE::_ADD_CASH", "u32,i64->i64", WALLET, entra)
    local saldo: number? = if ok and type(dopo) == "number" and dopo >= 0 then dopo else tasca() -- risposta persa: si rilegge
    return math.clamp((saldo or prima) - prima, 0, entra), false
end

-- la scritta sul baule, col valore di quello che ha addosso
function Cassone.scritta(p: string): string
    local o = op or D.cred
    local tot = if o and (o.fase == "pulito" or o.fase == "rientro") then refurtiva_nuova(p) else nil
    return T("pr_deposita") .. (if tot and tot > 0 then " (+" .. soldi(tot) .. ")" else "")
end

local ultimo_giorno: number? = nil
-- a mezzanotte la polizia svuota il baule e la paga passa nella busta: niente accrediti automatici
local function mezzanotte()
    local ok, g = call("CLOCK::GET_CLOCK_DAY_OF_MONTH", "->i32")
    if not ok or type(g) ~= "number" or g == ultimo_giorno then
        return
    end
    local prima = ultimo_giorno
    ultimo_giorno = g
    if prima then
        D.giorni += 1
        Baule.mezzanotte()
        Busta.mezzanotte()
        -- gia' consegnata: si chiude da sola (nel ciclo, piu' sotto). Se ha ancora roba del covo resta aperta, ma solo fino alla prossima
        if op and op.consegnato then
            local p = me()
            local tot = if p and personaggio(p) == op.chi then refurtiva_nuova(p) else nil -- borsa non letta: nel dubbio ne ha
            op.chiudi = op.sera == true or (p ~= nil and tot == 0 and not Baule.resta(p))
            op.sera = true
            log("mezzanotte: operazione consegnata, " .. (if op.chiudi then "si chiude" else "resta aperta: ha ancora roba del covo, o non si legge"))
        end
        ricorda_op()
    end
end

-- L'operazione consegnata si chiude, ma la roba del covo non ancora consegnata (in auto, addosso, in mano) si paga lo stesso, con la sua
-- percentuale e quello che resta del suo tetto, fino al prossimo covo ripulito. D.cred va al posto dell'operazione in Baule e in deposita.
-- D.lasciati = quella che si e' vista: serve se un altro assalto comincia mentre ce l'ha a tracolla
function introduzione.credito()
    local p = me()
    local _, nuove = nil, {}
    if p and personaggio(p) == op.chi then
        _, nuove = refurtiva_nuova(p)
    end
    for item, n in nuove do
        local k = tostring(item)
        D.lasciati[k] = (D.lasciati[k] or 0) + n
    end
    D.cred = { covo = op.covo.nome, fase = "rientro", consegnato = true, chi = op.chi, pct = op.pct or PERCENTUALE[grado()], pagata = op.pagata or 0 }
    log("operazione consegnata: se resta roba del covo si paga ancora al " .. D.cred.pct .. "%")
end
-- quanta roba del covo esce dalla tracolla lontano dalla consegna: in auto, a terra o in mano. Se torna, si toglie dal conto
function introduzione.lasciati_passo(p: string)
    local inv = inventario(p)
    for item in if inv then REFURTIVA else {} do
        local q, k = quantita(inv, item), tostring(item)
        if q then
            local nuova = math.max(0, q - (D.pagato[k] or 0))
            local via = (op.tracolla[k] or nuova) - nuova
            op.tracolla[k] = nuova
            if via ~= 0 then
                local n = math.max(0, (D.lasciati[k] or 0) + via)
                D.lasciati[k] = if n > 0 then n else nil
                salva()
            end
        end
    end
end
-- refurtiva del covo vista addosso durante l'assalto, o dopo il primo sparo un borsone in mano che non si sa cosa contiene: finche' non
-- la consegna, "Niente da consegnare" prima avvisa, dovunque sia finita (in auto, a terra, venduta). Resta nella partita
function introduzione.vista(p: string)
    if D.vista == op.covo.nome then
        return
    end
    local inv = inventario(p)
    local cosa = if op.sparato and borsone_in_mano(p) and Baule.resta(p) then "un borsone in mano" else nil
    for item in if inv then REFURTIVA else {} do
        local q, k = quantita(inv, item), tostring(item)
        if q and q > math.min(D.pagato[k] or 0, (D.minimi[k] or math.huge) - 1) then
            cosa = string.format("%08X", item)
            break
        end
    end
    if cosa then
        D.vista = op.covo.nome
        log("refurtiva del covo vista: " .. cosa)
        salva()
    end
end
-- pagata (o ripresa dal conto): quella che non aveva a tracolla arrivando alla consegna era tra la lasciata, e non lo e' piu'. Se no, comprata la
-- stessa roba, nel prossimo assalto varrebbe come del covo. op.arrivo = a tracolla all'arrivo; a operazione chiusa era tutta tra la lasciata
function introduzione.pagati(cosa: { [number]: number }, ripresi: boolean)
    for item, n in cosa do
        local k = tostring(item)
        local arrivo = if op then op.arrivo or {} else {}
        if ripresi and op then
            arrivo[k] = (arrivo[k] or 0) + n
            op.arrivo = arrivo
        else
            local sua = if ripresi then 0 else math.min(n, arrivo[k] or 0)
            arrivo[k] = (arrivo[k] or 0) - sua
            local resta = math.max(0, (D.lasciati[k] or 0) + (if ripresi then n else sua - n))
            D.lasciati[k] = if resta > 0 then resta else nil
        end
    end
end

---------------------------------------------------------------- operazione

-- tutti i modelli dei membri delle gang del gioco (g_m_m_*, dai file del gioco)
-- i campi delle gang (modelli g_m_m_cmp_<tipo>): cosa c'e' dentro
local TIPI = { ccart = true, chop = true, cmush = true, drgkp = true, ectsy = true, grlab = true, indwg = true,
    narbr = true, wpnex = true } -- i nomi sono nei testi: tipo_<tipo>
local DROGA = { cmush = true, drgkp = true, ectsy = true, grlab = true, indwg = true, narbr = true }
local function tipo_di(nome: string?): string?
    if nome == nil then
        return nil
    end
    local t = string.match(nome, "cmp_(%a+)")
    return if t and TIPI[t] then t else nil
end

local GANG_MODELS = {
    "g_m_m_cashcity_00", "g_m_m_cmp_ccart_00", "g_m_m_cmp_ccart_grd_00", "g_m_m_cmp_chop_00",
    "g_m_m_cmp_chop_grd_00", "g_m_m_cmp_cmush_00", "g_m_m_cmp_cmush_grd_00", "g_m_m_cmp_drgkp_grd_00",
    "g_m_m_cmp_ectsy_00", "g_m_m_cmp_grlab_00", "g_m_m_cmp_indwg_00", "g_m_m_cmp_indwg_grd_00",
    "g_m_m_cmp_narbr_00", "g_m_m_cmp_wpnex_00", "g_m_m_cmp_wpnex_grd_00", "g_m_m_coa_cartel_00",
    "g_m_m_fap_00", "g_m_m_fap_01", "g_m_m_fap_02", "g_m_m_finalchapter_00",
    "g_m_m_finalchapter_grd_00", "g_m_m_finalchapter_ldr_00", "g_m_m_fro_barbw_00", "g_m_m_fro_cigar_00",
    "g_m_m_fro_exotc_00", "g_m_m_fro_gasme_00", "g_m_m_guardia_00", "g_m_m_guardia_grd_00",
    "g_m_m_guardia_ldr_00", "g_m_m_italian_mafia_00", "g_m_m_italian_mafia_01", "g_m_m_italian_mafia_02",
    "g_m_m_kingfishers_00", "g_m_m_kingfishers_grd_00", "g_m_m_kingfishers_ldr_00", "g_m_m_koltandassoc_00",
    "g_m_m_koltandassoc_grd_00", "g_m_m_koltandassoc_ldr_00", "g_m_m_m7mara_00", "g_m_m_m7mara_01",
    "g_m_m_m7mara_grd_00", "g_m_m_m7mara_ldr_00", "g_m_m_penthouse_security_00", "g_m_m_penthouse_security_01",
    "g_m_m_polillanegra_00", "g_m_m_polillanegra_01", "g_m_m_polillanegra_02", "g_m_m_polillanegra_grd_00",
    "g_m_m_polillanegra_ldr_00", "g_m_m_san4san_00", "g_m_m_san4san_cooks_00", "g_m_m_san4san_grd_00",
    "g_m_m_san4san_ldr_00",
    "g_m_y_pttyoungins_00", "g_m_m_pttyoungins_grd_00", "g_m_m_pttyoungins_ldr_00", -- visti a Southside 3 il 30/12: 0x7BF0A84891A9A1CD, 0x304BA43AF11FFCD4, 0xCD6D751BA0862BF7
}
-- "0x00AB.." e "0xab.." diventano la stessa chiave
local function chiave(h: any): string
    local t = string.lower(tostring(h))
    t = string.gsub(t, "^0x", "")
    t = string.gsub(t, "^0+", "")
    return t
end
local gang_set: { [string]: string }? = nil
local function gang_hash(): { [string]: string }
    if gang_set then
        return gang_set
    end
    local s: { [string]: string } = {}
    for _, nome in GANG_MODELS do
        local h = NpcDirector.resolve_model_hash(nome)
        if h then
            s[chiave(h)] = nome
        end
    end
    gang_set = s
    return s
end

local nearby_out = buffer.create(8)
-- le persone vicine (stesso metodo verificato di Leonida Patrol: PED::GET_PED_NEARBY_PEDS h,buf,i32->)
local function vicini(p: string): { string }
    local l: { string } = {}
    buffer.fill(nearby_out, 0, 0)
    Cassone.annuncia("assalto", "PED::GET_PED_NEARBY_PEDS")
    local ok = Nativi.prova("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", p, nearby_out, -1)
    if not ok then
        return l
    end
    local addr = buffer.readu32(nearby_out, 4) * 4294967296 + buffer.readu32(nearby_out, 0)
    if addr < 65536 then
        return l
    end
    local mem = vise.memory.read(addr, 1024) or vise.memory.read(addr, 256)
    if mem == nil then
        return l
    end
    local seen: { [string]: boolean } = {}
    local off = 0
    while off + 16 <= buffer.len(mem) do
        local h = buffer.readstring(mem, off, 16)
        if h ~= p and not seen[h] and vise.native.handle_valid(h) then
            seen[h] = true
            local oke, ex = call("ENTITY::DOES_ENTITY_EXIST", "h->b", h)
            if oke and ex == true then
                local okt, kind = call("ENTITY::GET_ENTITY_TYPE", "h->u32", h)
                if okt and kind == 1 then
                    table.insert(l, h)
                end
            end
        end
        off += 8
    end
    return l
end

-- Chi conta per finire l'assalto. A La Perle tutto il quartiere e' San4San: li' solo dentro l'edificio, r = 40 (in gioco i difensori erano a
-- 4, 5 e 6 m a La Perle 2 e a 18 a La Perle 3). Altrove 120: nessuno ha misurato quanto il punto sia lontano da loro, e a Mariana County 1
-- le guardie erano a 84 e 86 m. In un campo criminale i modelli dei campi (cmp) contano sempre fino a 120
local RAGGIO, FUGA = 120, 145
local function dentro(covo: any, modello: any, x: number, y: number): boolean
    local r = covo.r or RAGGIO
    if covo.gang == "Criminali" and tipo_di(gang_hash()[chiave(modello)]) then
        r = RAGGIO
    end
    return dist(x, y, covo.x, covo.y) <= r
end
-- i criminali in piedi entro 120 m dal covo (chi e' fuori combattimento vale come caduto): per la polizia e i rinforzi
-- I modelli dei PTT Youngin si conoscono dal 30/12 (tre, forse non tutti). Di riserva, solo ai loro covi: finche' non si e' visto nessuno
-- dell'elenco, vale come gang anche chi entro 120 m dal centro spara o combatte contro Jason (sparano da dentro verso la strada), e resta tale, e chi
-- Jason ha ucciso entro 60 m (corpi). Non gli agenti, i poliziotti e gli animali
local function estraneo(h: string): boolean
    local _, umano = call("PED::IS_PED_HUMAN", "h->b", h)
    local okc, agente = call("PED::_IS_PED_A_COP", "h->b", h)
    return umano == true and okc and agente ~= true and not Rinforzi.nostro(h)
end
local function segna_estraneo(h: string, perche: string)
    op.strani = op.strani or {}
    op.strani[h] = true
    local _, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
    log("al covo " .. perche .. " uno che non e' in elenco: " .. tostring(m))
end
-- la gente dei laboratori, vista combattere al covo dei PTT il 30/12 (cmp_abcc_m_00, cmp_abcc_f_00): forse lavoranti disarmati. Ai covi PTT contano
-- quando sparano o combattono contro Jason, e per altri 20 s; da pacifici non tengono aperto il covo. Su Cassone: le variabili del file sono al limite
Cassone.LAVORANTI = { ["930b25cfe2bd89f4"] = true, ["866dfbb27ca03a36"] = true } -- vise-validate: model-hash
function Cassone.pacifico(h: string): boolean -- uno di loro, che non combatte piu'
    local da = op.lavoranti and op.lavoranti[h]
    return da ~= nil and Fuori.adesso() - da > 20
end
function Cassone.lotta(h: string, p: string): boolean
    local _, contro = call("PED::IS_PED_IN_COMBAT", "h,h->b", h, p)
    local _, spara = call("PED::IS_PED_SHOOTING", "h->b", h)
    if (contro == true or spara == true) and not morto(h) then
        op.lavoranti = op.lavoranti or {}
        if not op.lavoranti[h] then
            segna_estraneo(h, "ti combatte")
        end
        op.lavoranti[h] = Fuori.adesso()
    end
    return op.lavoranti ~= nil and op.lavoranti[h] ~= nil and not Cassone.pacifico(h)
end
local function criminali(p: string, covo: any): { string }
    local hs = gang_hash()
    local l, altri = {}, {}
    local mia = op ~= nil and op.covo == covo and (op.fase == "pronti" or op.fase == "assalto")
    local cerca_altri = mia and covo.gang == "PTT Youngin" and not op.nota
    for _, h in vicini(p) do
        local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        local lavora = ok and mia and covo.gang == "PTT Youngin" and Cassone.LAVORANTI[chiave(m)] == true
        local nota = ok and (hs[chiave(m)] ~= nil or mia and op.strani ~= nil and op.strani[h] == true)
        if lavora then
            local x, y = pos(h)
            if x and dist(x, y :: number, covo.x, covo.y) < 120 and not Fuori.battuto(h) and Cassone.lotta(h, p) then
                table.insert(l, h)
            end
        elseif nota and not Fuori.battuto(h) or ok and not nota and cerca_altri then
            local x, y = pos(h)
            if x and dist(x, y :: number, covo.x, covo.y) < 120 then
                table.insert(if nota then l else altri, h)
                if mia and nota and hs[chiave(m)] then
                    op.nota = true
                end
            end
        end
    end
    for _, h in if cerca_altri and not op.nota then altri else {} do
        local _, contro = call("PED::IS_PED_IN_COMBAT", "h,h->b", h, p)
        local _, spara = call("PED::IS_PED_SHOOTING", "h->b", h)
        if (contro == true or spara == true) and not morto(h) and estraneo(h) then
            segna_estraneo(h, "ti combatte")
            table.insert(l, h)
        end
    end
    return l
end

-- quelli dentro il raggio dell'edificio, e quelli che stanno solo li' intorno
local function difensori(p: string, covo: any): ({ string }, { string })
    local si, no = {}, {}
    for _, h in criminali(p, covo) do
        local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        local x, y = pos(h)
        if ok and x then
            table.insert(if dentro(covo, m, x, y :: number) then si else no, h)
        end
    end
    return si, no
end

-- per il log: chi c'e' intorno (modello e distanza), per capire chi difende il covo
local function chi_ce(p: string, covo: any)
    local hs = gang_hash()
    local righe = {}
    for _, h in vicini(p) do
        local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        local x, y = pos(h)
        if ok and x then
            table.insert(righe, string.format("%s %.0fm%s", hs[chiave(m)] or tostring(m),
                dist(x, y :: number, covo.x, covo.y), if morto(h) then " morto" else ""))
        end
    end
    local jx, jy = pos(p)
    log(string.format("intorno al covo: %d, Jason a %.0f m", #righe, if jx then dist(jx, jy :: number, covo.x, covo.y) else -1))
    for i = 1, #righe, 6 do -- vise.log taglia le righe lunghe
        log("intorno al covo: " .. table.concat(righe, ", ", i, math.min(i + 5, #righe)))
    end
    -- il tipo del campo, dai modelli visti
    local conta: { [string]: number } = {}
    for _, h in vicini(p) do
        local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        local t = if ok then tipo_di(hs[chiave(m)]) else nil
        if t then
            conta[t] = (conta[t] or 0) + 1
        end
    end
    local best, bn = nil, 0
    for t, n in conta do
        if n > bn then
            best, bn = t, n
        end
    end
    if best and covo.tipo ~= best then
        covo.tipo = best
        D.tipi[covo.nome] = best
        salva()
        log("tipo del covo " .. covo.nome .. ": " .. best)
    end
end

-- scoperta dei covi della droga: mentre giri, i membri dei campi della droga del gioco vicino a te
-- (almeno 2 dello stesso tipo) segnano un covo nuovo nell'app, se li' intorno non ce n'e' gia' uno
local function scopri(p: string)
    local hs = gang_hash()
    local gruppi: { [string]: { any } } = {}
    for _, h in vicini(p) do
        local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        local t = if ok then tipo_di(hs[chiave(m)]) else nil
        if t and DROGA[t] and not morto(h) then
            local x, y, z = pos(h)
            if x then
                gruppi[t] = gruppi[t] or {}
                table.insert(gruppi[t], { x, y, z })
            end
        end
    end
    -- la gang e' tornata in un covo segnato come ripulito o vuoto?
    local tornati: { [any]: number } = {} -- [covo] = quanti
    for _, h in vicini(p) do
        local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        if ok and hs[chiave(m)] and not Fuori.noto(h) and not morto(h) then -- chi si rialza dopo l'assalto non e' la gang che torna
            local x, y = pos(h)
            if x then
                for _, c in tutti_i_covi() do
                    if D.fatti[c.nome] and dentro(c, m, x, y :: number) then
                        tornati[c] = (tornati[c] or 0) + 1
                    end
                end
            end
        end
    end
    for c, n in tornati do
        if n >= 2 then
            D.fatti[c.nome] = nil
            salva()
            log("covo " .. c.nome .. ": la gang e' tornata")
            if introduzione.aperti() == "tutti" then -- se no non li puo' scegliere
                avviso(T("t_operazioni"), T("gang_tornata", nome_di(c)))
            end
        end
    end
    for t, l in gruppi do
        if #l >= 2 then
            local sx, sy, sz = 0, 0, 0
            for _, q in l do
                sx += q[1]
                sy += q[2]
                sz += q[3]
            end
            local x, y, z = sx / #l, sy / #l, sz / #l
            local gia = false
            for _, c in tutti_i_covi() do
                if dist(x, y, c.x, c.y) < 200 then
                    gia = true
                    if c.tipo == nil then
                        c.tipo = t
                        if not c.scoperto then
                            D.tipi[c.nome] = t
                        end
                        salva()
                    end
                    break
                end
            end
            if not gia then
                local n = 1
                for _, c in D.covi do
                    if c.tipo == t then
                        n += 1
                    end
                end
                local nome = t .. " " .. n
                table.insert(D.covi, { nome = nome, n = n, tipo = t, x = x, y = y, z = z, scoperto = true })
                nome = nome_di(D.covi[#D.covi])
                salva()
                log(string.format("covo scoperto: %s a %.0f, %.0f (%d criminali)", nome, x, y, #l))
                if introduzione.aperti() == "tutti" then
                    avviso(T("t_operazioni"), T("scoperto", nome))
                end
            end
        end
    end
end

local blip_covo: number? = nil
local function termina(motivo: string?, zitto: boolean?)
    if blip_covo then
        pcall(GameUI.remove_blip, blip_covo)
        blip_covo = nil
    end
    -- un assalto ordinato chiuso prima della consegna: la roba del covo che ha addosso vale ancora nel prossimo
    if op and D.foto == op.covo.nome and not op.consegnato then
        if not op.sparato then
            Ordine.ultimo = { nome = op.covo.nome, t = tick_tempo }
        end
        if op.fase ~= "andata" or op.gia or stato_covo(op.covo) then -- mai arrivato: la roba rimasta da prima resta com'e'
            local p = me()
            local inv = if p and personaggio(p) == op.chi then inventario(p) else nil
            local avanzo, tot = {}, 0
            for item in REFURTIVA do
                local q = if inv then quantita(inv, item) else nil
                local n = (q or 0) - (D.pagato[tostring(item)] or 0)
                if n > 0 then
                    avanzo[tostring(item)] = n
                    tot += n
                end
            end
            if inv then
                D.avanzo = avanzo
                log("roba del covo ancora addosso, vale nel prossimo assalto ordinato: " .. tot .. " pezzi")
            end
        end
    else
        D.avanzo = {}
    end
    local testo = if motivo then motivo elseif op and op.consegnato then T("conclusa") else T("annullata")
    if op and (op.consegnato or op.fase == "pulito" or op.fase == "rientro") then -- non ripulito: si riprova, e quella presa puo' stare in auto
        D.vista = nil
    end
    op = nil
    D.foto = nil
    Baule.op_chiusa()
    ricorda_op()
    if zitto then
        log("operazione posata")
    else
        avviso(T("t_operazioni"), testo)
    end
end

-- l'operazione lasciata aperta: manca solo la consegna
local function riprendi_op()
    if D.op then
        local l = tutti_i_covi()
        for _, c in COVI do
            if c.via then
                table.insert(l, c) -- la refurtiva presa li' prima si consegna lo stesso
            end
        end
        for _, c in l do
            if c.nome == D.op.covo then
                op = { covo = c, fase = "rientro", ripresa = true, sparato = true, t = 0, chi = D.op.chi, pct = D.op.pct,
                    pagata = D.op.pagata, consegnato = D.op.consegnato, sera = D.op.sera }
                log("operazione ripresa: " .. c.nome .. ", refurtiva da consegnare")
            end
        end
        if not op then
            D.op = nil
        end
    end
end

-- i prompt della base: tolti qui, prompt_passo li rimette dove servono
local pr_spog: any = nil
local pr_cass: any = nil
local function via_prompt()
    for _, id in { pr_spog or 0, pr_cass or 0 } do
        pcall(Prompt.remove, id)
    end
    pr_spog, pr_cass = nil, nil
end

local function lascia_operazione()
    if blip_covo then
        pcall(GameUI.remove_blip, blip_covo)
        blip_covo = nil
    end
    op, ritiro = nil, nil
    Baule.scorda()
    Busta.scorda()
    Cassone.arredo.scorda()
    Cassone.armi.scorda()
    Cassone.poltrona.via()
    Cassone.rottame.scorda()
    Cassone.prima = nil
end

-- hai caricato un'altra partita: quello che stava succedendo non c'e' piu'
function partita_passo()
    if not Stato.passo(D) then
        return
    end
    lascia_operazione()
    ultimo_giorno = nil
    vestire, miei_vestiti = nil, {}
    giubbotto.armadio.scorda()
    chi_ora, ped_ora, in_tenuta = nil, nil, false -- li rilegge chi_passo
    via_prompt()
    pcall(Casa.scorda)
    Messaggi.scorda()
    Ordine.scorda()
    Quota.scorda()
    introduzione.da_capo()
    riprendi_op()
    introduzione.detto = nil
    vise.storage.set("assalto", D)
end

-- apre l'operazione. Torna nil, oppure la chiave del testo che dice perche' no (con quello che ci va dentro)
-- ordinata = da Hargrove: se si era gia' aperta e lo script e' ripartito, vale la foto della borsa di allora (roba del covo compresa)
local function avvia(covo: any, ordinata: boolean?): (string?, ...any)
    if Nativi.ferme() then
        return "riavvia"
    end
    if not introduzione.permette(covo) then -- fino a Comandante solo il covo ordinato da Hargrove
        return introduzione.perche_no()
    end
    if op and not op.consegnato then
        return "gia_op"
    end
    if not in_tenuta then
        return "prima_tenuta"
    end
    local come, resta = stato_covo(covo)
    if come then
        return "gia_fatto", nome_di(covo), if come == "ripulito" then T("gia_ripulito") else T("gia_vuoto"),
            resta, if resta == 1 then T("giorno") else T("giorni")
    end
    if ritiro then
        return "consegna_in_corso"
    end
    local pf = me()
    local chi = if pf then personaggio(pf) else nil
    local gia = ordinata == true and op == nil and D.foto == covo.nome
    if op and op.consegnato then -- quella roba e' gia' stata consegnata, tranne quella rimasta indietro
        D.avanzo = {}
        introduzione.credito()
    end
    local resti = D.cred ~= nil and D.cred.chi == chi
    for k, n in if resti then D.lasciati else {} do
        D.avanzo[k] = math.max(D.avanzo[k] or 0, n)
    end
    if not pf or not chi or not (gia or foto_refurtiva(pf, ordinata or resti)) then
        log("operazione non iniziata: personaggio o borsa non leggibili")
        return "borsa_illeggibile"
    end
    if gia then
        log("operazione riaperta: vale la lettura della borsa di prima")
    else
        Baule.nuova_op()
    end
    if op then -- quella di prima ha gia' consegnato: si chiude da sola
        termina()
    end
    D.foto = if ordinata then covo.nome else nil
    D.vista = if D.vista == covo.nome then D.vista else nil
    salva()
    op = { covo = covo, fase = "andata", sparato = false, t = 0, chi = chi, tuoi = ordinata == true and Ordine.sparato(covo), gia = gia, resti = resti }
    local x, y = pos(pf)
    op.letta = gia or not x or dist(x, y :: number, covo.x, covo.y) < 170 -- se no la borsa si rilegge all'arrivo
    pcall(function()
        blip_covo = GameUI.blip({ coords = { covo.x, covo.y, covo.z }, text = nome_di(covo) } :: any)
    end)
    local u = Ordine.ultimo
    if not gia and not (ordinata and u and u.nome == covo.nome and tick_tempo - u.t < 240) then -- riaperta: gliel'avevamo gia' detto
        call("HUD::_SET_NEW_WAYPOINT_AT_COORD", "f32,f32,f32,i32->", covo.x, covo.y, covo.z, 0)
        avviso(T("t_operazioni"), T("op_via", nome_di(covo)))
    end
    return nil
end
local function inizia(covo: any)
    local C = introduzione.ordinato()
    local r = table.pack(avvia(covo, C ~= nil and C.nome == covo.nome)) -- quello ordinato lo e' anche se lo apre dall'app
    if r[1] then
        avviso(T("t_operazioni"), T(table.unpack(r, 1, r.n)))
    end
end

-- i membri conosciuti della gang a terra dentro il covo, o visti vivi li', si aggiungono a op.corpi. Torna quanti sono
local function corpi(p: string, covo: any): number
    local hs = gang_hash()
    op.corpi = op.corpi or {}
    for _, h in vicini(p) do
        local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        if ok and covo.gang == "PTT Youngin" and not op.nota and not hs[chiave(m)] and not (op.strani and op.strani[h]) and morto(h) then
            local x, y = pos(h) -- steso da fuori, prima di poterlo vedere combattere
            if x and dist(x, y :: number, covo.x, covo.y) < 60 and estraneo(h) and Fuori.ucciso(h, p) then
                segna_estraneo(h, "hai steso")
            end
        end
        if ok and (hs[chiave(m)] or op.strani and op.strani[h]) and Fuori.battuto(h) then
            local x, y = pos(h)
            if x and (dentro(covo, m, x, y :: number) or op.vivi and op.vivi[h] or op.tuoi and dist(x, y :: number, covo.x, covo.y) < RAGGIO) then
                op.corpi[h] = true
            end
        end
    end
    local n = 0
    for h in op.corpi do
        if esiste(h) and not Fuori.battuto(h) then -- si e' rialzato
            op.corpi[h] = nil
        else
            n += 1
        end
    end
    return n
end
local function covo_ripulito(p: string, c: any)
    op.fase, op.sparato = "pulito", true
    D.cred, D.lasciati = nil, {} -- da adesso conta questa operazione, anche per la roba di prima
    ricorda_op()
    segna(c, "ripulito")
    call("PLAYER::CLEAR_PLAYER_WANTED_LEVEL", "h->", p)
    avviso(T("t_operazioni"), dove("ripulito_ok"))
end
-- L'elenco del gioco da' solo chi e' vicino a Jason, al massimo 32: dal bordo della zona chi e' dentro il covo non si vede (28/12: Southside 3
-- segnato vuoto da 85 m, con la gang li'). Vuoto si puo' dire solo da qui dentro
local function da_presso(p: string, d: number): boolean
    return d < 25 or d < 45 and #vicini(p) < 30
end
-- visti solo sconosciuti che combattevano, o stesi da Jason: potevano essere passanti. Ripulito si dice dopo 20 s dentro il covo senza vederne altri
local function incerto(): boolean
    return op.strani ~= nil and not op.nota and (op.presso or 0) <= 20
end
local function covo_senza_nessuno(p: string, c: any, perche: string)
    chi_ce(p, c)
    log("covo vuoto: " .. perche)
    segna(c, "vuoto")
    termina(T("covo_vuoto"))
end

-- Quello che ha all'arrivo al covo e' suo: comprato o venduto per strada non conta. Dopo si segna solo se la roba sua e' scesa (D.minimi):
-- se alla consegna, col covo ripulito, non risulta niente da pagare perche' la sua l'ha venduta o persa, vale quella presa da allora in poi.
-- Finche' qualcosa e' da pagare non si tocca niente: potrebbe averla solo posata in auto
local function borsa_passo(p: string, px: number, py: number, d: number, dt: number)
    op.borsa_t = (op.borsa_t or 0) + dt
    if op.borsa_t < 1 or morto(p) or personaggio(p) ~= op.chi then
        return
    end
    op.borsa_t = 0
    local consegna = Baule.PUNTO
    if op.fase ~= "pulito" and op.fase ~= "rientro" or not consegna or dist(px, py, consegna.x, consegna.y) <= 32 then
        if (op.fase == "pulito" or op.fase == "rientro") and (op.tracolla or not op.arrivo) then
            local _, nuove = refurtiva_nuova(p) -- subito dopo un caricamento vicino al taxi non c'e' altro da sapere
            if nuove then
                op.arrivo = op.tracolla or {}
                for item, n in if op.tracolla then {} else nuove do
                    op.arrivo[tostring(item)] = n
                end
            end
        end
        op.tracolla = nil
    else
        op.arrivo = nil
        op.tracolla = op.tracolla or {}
        introduzione.lasciati_passo(p)
    end
    if op.consegnato then
        return
    end
    if not op.letta then
        if d < 170 or op.fase ~= "andata" then
            op.letta = op.fase ~= "andata" and op.fase ~= "pronti" or foto_refurtiva(p, D.foto == op.covo.nome or op.resti)
        end
        return
    end
    introduzione.vista(p)
    local C = Baule.PUNTO
    if not C or dist(px, py, C.x, C.y) > 32 then -- piu' vicino il conto lo tiene il baule
        op.alla_consegna = nil
        local inv = inventario(p)
        for item in if inv then REFURTIVA else {} do
            local q, k = quantita(inv, item), tostring(item)
            if q and q < (if D.minimi[k] then D.minimi[k] - 1 else D.pagato[k] or 0) then
                D.minimi[k] = q + 1 -- lo zero nel salvataggio non resta
                salva()
            end
        end
    elseif not op.alla_consegna and (op.fase == "pulito" or op.fase == "rientro") and next(D.minimi) then
        local tot = refurtiva_nuova(p)
        if tot == nil then
            return
        end
        op.alla_consegna = true
        if tot == 0 then
            for k, q in D.minimi do
                D.pagato[k] = math.min(D.pagato[k] or 0, q - 1)
            end
            log("borsa: la roba sua era scesa durante l'assalto, vale quella presa dopo")
            D.minimi = {}
            salva()
        end
    end
end
local function op_passo(p: string, px: number, py: number, pz: number, dt: number)
    local c = op.covo
    op.t += dt
    local d = dist(px, py, c.x, c.y)
    borsa_passo(p, px, py, d, dt)
    if op.fase == "andata" then
        if d < 170 then
            op.fase = "pronti"
            avviso(T("t_operazioni"), T("al_covo"))
        end
    elseif op.fase == "pronti" then
        -- arrivato: c'e' la gang? 20 s dentro il covo (da_presso) senza nessuno in piedi: e' finita. 60 se ne aveva visti e non ci sono caduti suoi.
        -- Con dei caduti: se il giocatore ha sparato li', o se li ha visti vivi l'operazione, l'ha ripulito lui; se erano gia' a terra, un altro
        if d < 90 and not morto(p) then
            op.cerca = (op.cerca or 0) + dt
            op.cerca_ritmo = (op.cerca_ritmo or 0) + dt
            if op.cerca_ritmo >= 1.5 then
                op.presso = (op.presso or 0) + (if da_presso(p, d) then op.cerca_ritmo else 0)
                op.cerca_ritmo = 0
                local vivi, altri = difensori(p, c)
                op.passanti, op.intorno = op.passanti or {}, op.intorno or {}
                for _, h in altri do
                    op.passanti[h], op.intorno[h] = true, "vivo"
                end
                op.vivi = op.vivi or {}
                for i = #vivi, 1, -1 do
                    if op.vivi[vivi[i]] or not Fuori.giu(vivi[i]) and not Fuori.ignota(vivi[i]) then
                        op.vivi[vivi[i]], op.intorno[vivi[i]] = true, "vivo"
                    else -- era gia' a terra quando l'ha visto, o lo si sapra' al prossimo giro
                        table.remove(vivi, i)
                    end
                end
                corpi(p, c)
                if #vivi > 0 then
                    op.cerca, op.presso = 0, 0
                    if not op.gang_vista then
                        op.gang_vista = true
                        log("gang presente al covo")
                    end
                end
            end
            if op.cerca > 20 and op.cerca_ritmo == 0 then
                local n, suoi = corpi(p, c), op.tuoi
                for h in op.corpi do
                    suoi = suoi or op.vivi[h] or Fuori.da_lui(h, p)
                end
                if n > 0 and suoi and Fuori.da_rileggere(op, Fuori.adesso() - op.cerca, c) > 0 then -- uno potrebbe essersi rialzato
                    if op.cerca > 60 and not op.detto_vivo then
                        op.detto_vivo = true
                        avviso(T("t_operazioni"), T("resta_vivo"))
                    end
                elseif n > 0 and suoi and not incerto() then
                    chi_ce(p, c)
                    log(string.format("covo ripulito prima del primo sparo visto: %d a terra%s", n, if op.tuoi then ", il giocatore aveva sparato" else ", erano vivi al suo arrivo"))
                    covo_ripulito(p, c)
                    return
                else
                    -- dei PTT Youngin forse non si conoscono tutti i modelli, e gli altri si riconoscono solo quando combattono: piu' tempo per farsi avanti
                    local quanto = if op.gang_vista or c.gang == "PTT Youngin" then 60 else 20
                    if op.presso > quanto then
                        covo_senza_nessuno(p, c, if n > 0 then n .. " a terra, ma non sono suoi" else string.format("nessuno in piedi da %d s", quanto))
                        return
                    elseif not op.detto_entra and not da_presso(p, d) then
                        op.detto_entra = true
                        avviso(T("t_operazioni"), T("non_vedo"))
                    end
                end
            end
        end
        -- l'assalto parte al primo sparo, tuo o dei criminali (la sparatoria richiama la polizia del gioco), o al primo della gang messo giu' in silenzio
        local oks, spara = call("PED::IS_PED_SHOOTING", "h->b", p)
        local chi = if oks and spara == true and d < 120 then "tu" else nil
        if chi == nil and d < 150 then
            op.spari_ritmo = (op.spari_ritmo or 0) + dt
            if op.spari_ritmo >= 0.5 then
                op.spari_ritmo = 0
                for _, h in difensori(p, c) do
                    local okc, sc = call("PED::IS_PED_SHOOTING", "h->b", h)
                    if okc and sc == true then
                        chi = "criminali"
                        break
                    end
                end
                if not chi and d < 120 and not morto(p) then
                    local suo = nil
                    for _, l in { op.vivi or {}, op.corpi or {} } do -- messo giu' da altri non fa partire niente
                        for h in l do
                            suo = suo or (esiste(h) and Fuori.battuto(h) and Fuori.da_lui(h, p) and h)
                        end
                    end
                    if suo then
                        chi, op.primo = "nessuno: uno della gang e' gia' giu'", suo
                    end
                end
            end
        end
        if chi then
            op.fase = "assalto"
            op.sparato = true
            op.visti, op.presso = 0, 0
            if op.primo then -- era in piedi un attimo fa: si conta tra i caduti
                op.nemici, op.visti = { [op.primo] = "vivo" }, 1
                op.intorno = op.intorno or {}
                op.intorno[op.primo] = "vivo"
            end
            op.da_vicino = d < 120
            chi_ce(p, c)
            log("assalto: primo sparo di " .. chi)
            avviso(T("t_operazioni"), T("assalto_via"))
        end
    elseif op.fase == "assalto" then
        -- se ne va e il covo non e' ripulito: glielo si dice una volta per uscita. Da morto no, e un assalto ordinato finisce li'
        if morto(p) then
            op.fuori = op.fuori or D.foto == c.nome
        elseif d < 100 then
            op.da_vicino, op.fuori = true, nil
        elseif d >= (if op.da_vicino then 120 else 170) and not op.fuori and personaggio(p) == op.chi then
            op.fuori = true
            avviso(T(if introduzione.ordinato() then "obiettivo" else "t_operazioni"), T("torna_covo"))
            call("HUD::_SET_NEW_WAYPOINT_AT_COORD", "f32,f32,f32,i32->", c.x, c.y, c.z, 0)
        end
        op.ritmo = (op.ritmo or 0) + dt
        if op.ritmo >= 1.5 then
            op.ritmo = 0
            op.nemici = op.nemici or {} -- [criminale] = "vivo" | "caduto"
            op.passanti, op.intorno = op.passanti or {}, op.intorno or {} -- intorno = chiunque della gang visto vivo entro 120 m
            local qui, altri = difensori(p, c)
            op.basta = op.basta or (op.caduti or 0) >= 15 -- una volta raggiunti, anche se poi uno si rialza
            for _, h in qui do
                op.intorno[h] = "vivo"
                -- caduti almeno tre, chi arriva dalla strada non tiene aperto l'assalto
                -- e da quindici in poi nemmeno chi arriva dopo: in certi covi il gioco ne manda di continuo (31 a Mariana County 2, il 27/12)
                if not op.nemici[h] and not (op.passanti[h] and (op.caduti or 0) >= 3) and not op.basta then
                    op.nemici[h] = "vivo"
                    op.visti = (op.visti or 0) + 1
                end
            end
            for _, h in altri do
                op.passanti[h], op.intorno[h] = true, "vivo"
            end
            for h, come in op.intorno do
                local giu = esiste(h) and Fuori.battuto(h)
                if come == "vivo" and giu then
                    op.intorno[h] = "caduto"
                    op.caduti_intorno = (op.caduti_intorno or 0) + 1
                elseif come == "caduto" and not giu and esiste(h) then -- si e' rialzato
                    op.intorno[h] = "vivo"
                    op.caduti_intorno -= 1
                end
            end
            for h, come in op.nemici do
                local giu = esiste(h) and Fuori.battuto(h)
                if come == "vivo" and giu then
                    op.nemici[h] = "caduto"
                    op.caduti = (op.caduti or 0) + 1
                elseif come == "caduto" and not giu and esiste(h) then
                    op.nemici[h] = "vivo"
                    op.caduti -= 1
                end
            end
            -- a terra o lontano dal covo non si va avanti: il gioco toglie la gang quando te ne vai, non l'hai battuta tu
            if (op.visti or 0) > 0 and (d >= 120 or morto(p)) then
                op.uscito, op.vuoto = true, 0
                op.quieto, op.fermi, op.detto_vivo = nil, 0, nil
                return
            end
            -- ancora in piedi: visti dentro e vivi. Chi esce dal raggio conta finche' combatte, e per altri 40 s
            op.usciti = op.usciti or {} -- [criminale] = { calmo, tutto }: giri da 1,5 s fuori dal raggio
            local nemici, tengono, metri = {}, 0, {} -- tengono = dentro, o fuori ma combattono
            for h, come in op.nemici do
                if come == "caduto" then
                    continue
                elseif not esiste(h) then -- sparito senza cadere: non e' battuto
                    op.nemici[h] = nil
                    op.spariti = true
                    continue
                elseif Cassone.pacifico(h) then
                    op.nemici[h] = nil
                    continue
                end
                local x, y = pos(h)
                local _, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
                local u = nil
                if x and dentro(c, m, x, y :: number) then
                    op.usciti[h] = nil
                    tengono += 1
                elseif x then
                    u = op.usciti[h] or { 0, 0 }
                    op.usciti[h] = u
                    local _, spara = call("PED::IS_PED_SHOOTING", "h->b", h)
                    local _, contro = call("PED::IS_PED_IN_COMBAT", "h,h->b", h, p)
                    -- dopo 3 minuti fuori, sparare o combattere vale solo se e' vicino al giocatore: se no un ped bloccato terrebbe aperto tutto
                    local lotta = (spara == true or contro == true) and (u[2] < 120 or dist(x, y :: number, px, py) < 50)
                    u[1], u[2] = if lotta then 0 else u[1] + 1, u[2] + 1
                    tengono += if lotta then 1 else 0
                end
                if x and (not u or u[1] <= 27 and dist(x, y :: number, c.x, c.y) < FUGA) then
                    table.insert(nemici, h)
                    table.insert(metri, dist(x, y :: number, c.x, c.y))
                else -- scappato, o ti ha seguito fuori: non tiene aperto l'assalto e non e' battuto
                    op.spariti = true
                end
            end
            if #nemici ~= op.rimasti then
                op.rimasti = #nemici
                table.sort(metri)
                for i, v in metri do
                    metri[i] = string.format("%.0f m", v)
                end
                log(string.format("criminali: %d visti, %d ancora in piedi%s", op.visti or 0, #nemici,
                    if #metri > 0 then " (" .. table.concat(metri, ", ", 1, math.min(5, #metri)) .. ")" else ""))
            end
            -- quelli messi giu' vivi si rileggono dopo che e' caduto l'ultimo: chi si e' rialzato mentre Jason era lontano tiene aperto l'assalto
            op.quieto = if tengono == 0 then op.quieto or Fuori.adesso() else nil
            local dubbi = if op.quieto then Fuori.da_rileggere(op, op.quieto, c) else 0
            -- un minuto senza che nessuno spari o si muova, e qualcuno e' vivo o da rileggere: si dice cosa fare, senza contarlo
            local ferma = d < 90 and (dubbi > 0 or #nemici > 0)
            for _, h in nemici do
                ferma = ferma and Fuori.fermo(h) >= 3
            end
            op.fermi = if ferma then (op.fermi or 0) + 1 else 0
            if op.fermi >= 40 and not op.detto_vivo then
                op.detto_vivo = true
                log(string.format("nessuno spara o si muove da un minuto: %d vivi, %d da rileggere%s", #nemici, dubbi, Fuori.descrivi(nemici)))
                avviso(T("t_operazioni"), T("resta_vivo"))
            end
            -- tre caduti e nessuno dentro, ne' fuori a combattere, da 5 s: ripulito. 20 s se in tre sono caduti solo contando chi era li' intorno.
            -- Non se il giocatore era scappato
            op.libero = if tengono == 0 and (op.visti or 0) > 0 and (op.caduti_intorno or 0) >= 3 and d < 90 and not op.uscito then (op.libero or 0) + 1 else 0
            if op.libero >= (if (op.caduti or 0) >= 3 then 4 else 14) and dubbi == 0 and not incerto() then
                covo_ripulito(p, c)
                return
            end
            if #nemici == 0 and (op.visti or 0) == 0 then
                if d >= 90 or morto(p) then -- si conta solo vicino al covo
                    return
                end
                op.cieco = (op.cieco or 0) + 1
                op.presso = (op.presso or 0) + (if da_presso(p, d) then 1.5 else 0)
                local n = corpi(p, c) + (op.caduti_intorno or 0)
                if n > 0 and dubbi > 0 then
                    return
                elseif op.cieco >= 14 and n > 0 and not incerto() then -- caduti prima che si potessero contare, o solo fuori dal raggio
                    log("covo ripulito: nessuno in piedi, caduti trovati a terra")
                    covo_ripulito(p, c)
                elseif op.cieco == 10 and n == 0 then
                    chi_ce(p, c)
                    avviso(T("t_operazioni"), T("non_vedo"))
                elseif op.cieco >= 37 and op.presso > 20 then -- altri 40 s
                    covo_senza_nessuno(p, c, "si e' sparato, ma nessuno della gang da 55 s")
                end
            elseif #nemici == 0 then
                -- con degli spariti: 20 s vicino al covo senza vedere nessuno, come all'arrivo
                op.vuoto = if op.spariti and d >= 90 then 0 else (op.vuoto or 0) + 1
                op.presso = (op.presso or 0) + (if da_presso(p, d) then 1.5 else 0)
                if op.spariti and op.vuoto >= 14 and (op.caduti or 0) + (op.caduti_intorno or 0) + (if c.gang == "PTT Youngin" then corpi(p, c) else 0) == 0 then -- non ne e' caduto nessuno: se ne sono andati
                    if op.presso > 20 then
                        covo_senza_nessuno(p, c, "se ne sono andati")
                    elseif not op.detto_entra and not da_presso(p, d) then
                        op.detto_entra = true
                        avviso(T("t_operazioni"), T("non_vedo"))
                    end
                elseif dubbi == 0 and not incerto() and op.vuoto >= (if op.spariti then 14 elseif (op.caduti or 0) < 3 then 8 else 3) then -- meno di tre: 12 s, ne puo' arrivare un altro
                    covo_ripulito(p, c)
                end
            else
                op.vuoto, op.spariti, op.presso = 0, nil, 0
            end
        end
    elseif op.fase == "pulito" then
        if d > 400 then
            op.fase = "rientro"
        end
    end
end

Fuori.inizia({ log = log, annuncia = Cassone.annuncia, esiste = esiste, morto = morto, metri = function(a: string, b: string): number
    local x, y = pos(a)
    local x2, y2 = pos(b)
    return if x and x2 then dist(x, y :: number, x2, y2 :: number) else math.huge
end, dal = function(h: string, c: any): number
    local x, y = pos(h)
    return if x then dist(x, y :: number, c.x, c.y) else math.huge
end })
Scudo.inizia({ log = log, vicini = vicini, criminali = criminali, pos = pos, esiste = esiste, morto = morto, giu = Fuori.giu, a_terra = Fuori.a_terra,
    nostro = Rinforzi.nostro })
-- vicini e officina della base (lib\assalto_casa.luau)
Casa.inizia({ calmo = Cassone.calma, veicoli = function(): any return Cassone.veicoli end, visto = Baule.visto, usata = Baule.usata, sua = Baule.sua, carico = Baule.carico,
    libero = function(): boolean -- non leggibile = in missione
        local ok, m = pcall((vise :: any).gameui.mission_flag)
        return ok and m == false
    end, log = log, D = D, esiste = esiste, morto = morto, pos = pos, vicini = vicini,
    nostro = Rinforzi.nostro, gang = function(h: string): boolean
        local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        return ok and gang_hash()[chiave(m)] ~= nil
    end, taxi = function(): any -- l'officina e' casa da quando ci si consegna
        return if D.intro.fase == "attivo" or D.intro.fase == "consegna" then Baule.PUNTO else nil
    end, socio = function(): boolean -- i vicini, qui e alla roulotte, invece da quando Jason ha accettato l'offerta
        local f = D.intro.fase
        return f ~= "attesa" and f ~= "contatto" and f ~= "incontro"
    end, paradise = Baule.PUNTO })
-- l'armadietto della roulotte (lib\assalto_arredo.luau)
Cassone.arredo = require("@/assalto_arredo")
Cassone.icone = require("@/assalto_icone")
-- l'Impaler dove si consegna la refurtiva (lib\assalto_rottame.luau)
Cassone.rottame = require("@/assalto_rottame")
Cassone.arredo.inizia({ log = log, Cassone = Cassone, esiste = esiste, D = D, salva = salva, spostato = via_prompt, trasloco = function()
    avviso(T("mod"), T("trasloco"))
end, casa = function(): boolean
    return D.intro.fase == "attivo" or D.intro.fase == "consegna"
end })
-- l'armadio delle armi della roulotte, solo con Homestead e il nostro plugin (lib\assalto_armi.luau)
Cassone.armi = require("@/assalto_armi")
Cassone.armi.inizia({ log = log, T = T, Prompt = Prompt, calmo = Cassone.calma, cede = via_prompt, sua = function(): boolean
    return D.spogliatoio ~= nil
end, occupato = function(): boolean
    return op ~= nil and (op.fase == "pronti" or op.fase == "assalto") or vestire ~= nil or ritiro ~= nil or Busta.tasto() or Cassone.rottame.occupato()
end })
Cassone.arredo.aggiungi(Cassone.armi.MOBILE)
-- la poltrona della roulotte (lib\assalto_poltrona.luau)
Cassone.poltrona = require("@/assalto_poltrona")
Cassone.poltrona.inizia({ log = log, T = T, Prompt = Prompt, calmo = Cassone.calma, cede = via_prompt, mano = borsone_in_mano, vicini = vicini, morto = morto,
    c_e = function(): boolean
        return Cassone.arredo.c_e("poltrona")
    end, occupato = function(): boolean
        return op ~= nil and (op.fase == "pronti" or op.fase == "assalto") or vestire ~= nil or ritiro ~= nil or Busta.tasto() or Cassone.armi.tasto()
            or Cassone.rottame.occupato() or Baule.occupato()
    end })
Cassone.arredo.aggiungi(Cassone.poltrona.MOBILE)
-- "Chiama rinforzi" (lib\assalto_rinforzi.luau)
Cassone.veicoli = require("@/assalto_veicoli")
Cassone.veicoli.inizia({ log = log, annuncia = Cassone.annuncia })
Cassone.rottame.inizia({ log = log, annuncia = Cassone.annuncia, esiste = esiste, morto = morto, mano = borsone_in_mano, Cassone = Cassone, leggi = Cassone.leggi, consegna = Cassone.consegna,
    casa = function(): boolean
        return D.intro.fase == "attivo" or D.intro.fase == "consegna"
    end, finita = function(p: string) -- baule richiuso: adesso Jason puo' tirare fuori il telefono
        if Cassone.prima then
            Cassone.prima = nil
            Baule.fatto(p)
        end
    end, senza = function(p: string)
        deposita(p, true)
    end, strana = function()
        avviso_consegna(T("scambia_borsone"))
    end })
Cassone.veicoli.aggancia(require("npc_director"))
Rinforzi.inizia({ T = T, log = log, vicini = vicini, annuncia = Cassone.annuncia, criminali = criminali, pos = pos, esiste = esiste, morto = morto,
    giu = Fuori.giu, a_terra = Fuori.a_terra, salva = salva, D = D, estraneo = estraneo, avviso = function(k: string)
        avviso(T("t_operazioni"), T(k))
    end })

-- i messaggi di Hargrove (lib\assalto_messaggi.luau)
Messaggi.inizia({ log = log, call = call, D = D, salva = salva, morto = morto, valido = valid, testi = TESTI, T = T, soldi = soldi, avviso = avviso, massimo = Stato.CHAT_MAX,
    ordine = function(): (string?, boolean)
        return introduzione.da_fare()
    end,
    rifiuta = function(): boolean
        return introduzione.rifiuta()
    end,
    squadra = function(): any
        local v = Rinforzi.pagina(op)
        return if v then { covo = op.covo.nome, resta = v.resta, occupata = v.occupata, attesa = v.attesa, volta = Rinforzi.MASSIMO - v.resta + 1 } else nil
    end,
    chiama = function()
        Rinforzi.chiama(op)
    end,
    finita = function(): boolean
        return op ~= nil and op.consegnato == true and D.intro.fase ~= "consegna" and not ritiro and not Baule.occupato() and not Cassone.rottame.occupato()
    end,
    chiudi = function(): boolean
        return introduzione.chiudi()
    end,
    mappa = function(): boolean
        return introduzione.mappa ~= nil and introduzione.mappa()
    end,
    luogo = function(id: string): string? -- dove aspetta Hargrove per una promozione
        return if introduzione.luogo then introduzione.luogo(id, D.lingua) else nil
    end,
    nome_covo = function(nome: string, id: string): string
        local storia = TESTI[D.lingua].nomi_storia
        if id == "prova_ordine" and storia and storia[nome] then
            return storia[nome]
        end
        for _, c in tutti_i_covi() do
            if c.nome == nome then
                return nome_di(c)
            end
        end
        return nome
    end })

-- la consegna nel baule e la busta (lib\assalto_baule.luau, lib\assalto_busta.luau)
do
    local okI, Incontro = pcall(require, "@/assalto_incontro")
    local okV, Via = pcall(require, "@/assalto_ritiro") -- senza, il taxi resta com'e'
    Baule.inizia({ log = log, vuota = Casa.vuota, calma = Cassone.calma, annuncia = Cassone.annuncia, via_taxi = if okV then Via else nil, D = D, T = T, soldi = soldi, valori = REFURTIVA, tetto = TETTO_PAGA, base = if okI then Incontro.base else nil,
        avviso = function(testo: string)
            avviso(T("t_consegna"), testo)
        end,
        pct = function(): number
            return PERCENTUALE[grado()]
        end,
        op = function(): any
            return op or D.cred
        end,
        ritiro = function(): boolean
            return ritiro ~= nil or Cassone.rottame.occupato()
        end,
        prova = function(): boolean
            return D.intro.fase == "consegna"
        end,
        pagati = introduzione.pagati,
        riuscita = function() -- consegnato nel baule di un taxi
            introduzione.favori_t, introduzione.favori_detto = 0, nil
        end,
        segna = ricorda_op, inventario = inventario, quantita = quantita, mano = borsone_in_mano, chi = personaggio, jason = Messaggi.jason,
        morto = morto, esiste = esiste, consegna = Messaggi.consegna })
    Busta.inizia({ log = log, calmo = Cassone.calma, D = D, T = T, soldi = soldi, salva = salva, Prompt = Prompt, tasca = tasca, tasca_max = TASCA_MAX,
        avviso = function(testo: string)
            avviso(T("t_busta"), testo)
        end,
        jason = Messaggi.jason, esiste = esiste, morto = morto, manda = Messaggi.manda, in_coda = Messaggi.in_coda, scarta = Messaggi.scarta,
        dai_contanti = dai_contanti })
end

---------------------------------------------------------------- telefono e menu

-- tempo in secondi (vise.time.clock, come gli altri script; se manca conta i tick)

local function orologio(): number
    local ok, t = pcall(function() return (vise :: any).time.clock() end)
    return if ok and type(t) == "number" then t else tick_tempo
end
local menu_aperto_a = 0
local menu_riaperto = false
-- gli 11 covi piu' vicini, le righe da mostrare, e in fondo la riga per chiudere
local function covi_vicini(): ({ any }, { string })
    local covi = introduzione.covi()
    local p = me()
    local px, py = 0, 0
    if p then
        local x, y = pos(p)
        px, py = x or 0, y or 0
    end
    local C = introduzione.ordinato() -- quello di Hargrove in cima
    table.sort(covi, function(a, b)
        local ha, hb = C ~= nil and a.nome == C.nome, C ~= nil and b.nome == C.nome
        if ha ~= hb then
            return ha
        end
        return dist(px, py, a.x, a.y) < dist(px, py, b.x, b.y)
    end)
    local righe = {}
    for i, c in covi do
        if i > 11 then
            break
        end
        table.insert(righe, string.format("%s  (%.1f km)", nome_di(c), dist(px, py, c.x, c.y) / 1000))
    end
    table.insert(righe, if op then T(if op.consegnato then "concludi_op" else "annulla_op") else T("chiudi"))
    return covi, righe
end
-- l'elenco del gioco: solo dal telefono, quando la pagina non si disegna, e solo per Jason. Da F4 no, vedi apri_scelta
local function scegli_covo()
    local io = me()
    if not io or Messaggi.jason(io) ~= true then
        return
    elseif introduzione.aperti() == "nessuno" then
        avviso(T("t_operazioni"), T(introduzione.perche_no()))
        return
    end
    menu_aperto_a = orologio()
    local covi, righe = covi_vicini()
    GameUI.menu(righe, {
        on_select = function(i: number)
            -- una scelta nello stesso istante dell'apertura e' il tasto che ha aperto il menu: non vale
            if orologio() - menu_aperto_a < 0.35 then
                log("menu covi: scelta immediata ignorata (" .. i .. ")")
                if not menu_riaperto then
                    menu_riaperto = true
                    pcall(scegli_covo)
                end
                return
            end
            menu_riaperto = false
            local p = me()
            if not p or Messaggi.jason(p) ~= true then -- cambiato personaggio con l'elenco aperto
                return
            elseif i <= #covi and i <= 11 then
                inizia(covi[i])
            elseif op then
                termina()
            end
        end,
    })
end

-- app del telefono, "Paradise Taxi": vise.gameui.phone.app_add con un'icona, poi app_poll a telefono aperto.
-- Se il nome cambia (oggi e' uguale nelle due lingue) si toglie e si rimette. C'e' solo in una partita sbloccata: Hargrove ha gia' scritto, oppure usavi gia' la mod (Messaggi.sbloccata).
local tel = { icona = nil :: string?, t = 0, prove = 0, nome = "", id = nil :: number?, aperta = false, schermata = nil :: number?, presto = nil :: number?, riapri = nil :: number?, chiusa_t = -1, serve = false, vecchia = false, ripiego = false }
local ICONE = { { "@/assets/taxi_icona.png", "assalto_taxi_icona" }, { "@/assets/icon.png", "assalto_icon" } } -- la seconda se la prima e' rifiutata
-- la pagina dell'app sul telefono (lib\assalto_tel.luau)
local okTEL, TEL = pcall(require, "@/assalto_tel")
if not okTEL then
    log("pagina del telefono non caricata: " .. tostring(TEL))
    TEL = nil
end
if TEL then -- l'app nuova, se c'e' phone-kit; senza, la disegna assalto_tel da solo
    local okW, Web = pcall(require, "@/assalto_web")
    if okW then
        TEL.web = Web
        introduzione.mappa = Web.usable
        Web.start(log)
    end
    local okN, Note = pcall(require, "@/assalto_note")
    TEL.note = if okN then Note else nil
end
-- i tasti del telefono spenti mentre la nostra app e' aperta (PAD::DISABLE_CONTROL_ACTION sui comandi del telefono)
local TASTI_TEL = { "INPUT_CELLPHONE_UP", "INPUT_CELLPHONE_DOWN", "INPUT_CELLPHONE_SELECT",
    "INPUT_CELLPHONE_SCROLL_FORWARD", "INPUT_CELLPHONE_SCROLL_BACKWARD", "INPUT_FRONTEND_UP", "INPUT_FRONTEND_DOWN",
    "INPUT_FRONTEND_ACCEPT", "INPUT_GAME_MENU_UP", "INPUT_GAME_MENU_DOWN", "INPUT_GAME_MENU_ACCEPT",
    "INPUT_CELLPHONE_LEFT", "INPUT_CELLPHONE_RIGHT", "INPUT_FRONTEND_LEFT", "INPUT_FRONTEND_RIGHT",
    "INPUT_GAME_MENU_LEFT", "INPUT_GAME_MENU_RIGHT", "INPUT_CELLPHONE_OPTION", "INPUT_CELLPHONE_EXTRA_OPTION",
    "INPUT_FRONTEND_X", "INPUT_FRONTEND_Y", "INPUT_GAME_MENU_OPTION", "INPUT_GAME_MENU_EXTRA_OPTION",
    "INPUT_GAME_MENU_TAB_LEFT", "INPUT_GAME_MENU_TAB_RIGHT", "INPUT_CELLPHONE_SCROLL_LEFT",
    "INPUT_CELLPHONE_SCROLL_RIGHT",
    "INPUT_ENTER", "INPUT_VEH_EXIT" } -- Y chiama i rinforzi: non deve anche farti salire o scendere da un'auto
local tasti_hash: { number }? = nil
-- B, solo nella parte nera: li' torna alla copertina, e il telefono deve restare aperto. DA VEDERE IN GIOCO se questi bastano
local TASTI_B = { "INPUT_CELLPHONE_CANCEL", "INPUT_FRONTEND_CANCEL", "INPUT_GAME_MENU_CANCEL" }
local function tasti_telefono_spenti(anche_b: boolean)
    if tasti_hash == nil then
        local l = {}
        for _, n in TASTI_TEL do
            table.insert(l, vise.joaat(n))
        end
        for i, n in TASTI_B do
            TASTI_B[i] = vise.joaat(n) :: any
        end
        tasti_hash = l
    end
    for _, h in if anche_b then TASTI_B :: any else {} do
        for _, gp in { 0, 2 } do
            call("0xF863094301664992", "i32,u32,b->", gp, h, true)
        end
    end
    for _, h in tasti_hash :: { number } do
        for _, gp in { 0, 2 } do
            call("0xF863094301664992", "i32,u32,b->", gp, h, true)
        end
    end
end

local tel_ctx: any = nil

-- Nella prima pagina del telefono c'e' posto per due app delle mod, e lo prende chi arriva prima (28/12: HomesteadRent ci mandava in seconda).
-- Appena il gioco risponde si prenota il posto, coi dati dell'ultima volta; se poi la partita e' senza app, la toglie icona_tel_passo
local function prenota_tel()
    if tel.id or (tel.presto or 0) >= 150 or not Messaggi.sbloccata() then
        return
    end
    tel.presto = (tel.presto or 0) + 1
    local g = (vise :: any).gameui
    if type(g) ~= "table" or type(g.phone) ~= "table" then
        return
    end
    local oko, aperto = pcall(g.phone.is_open)
    if oko and aperto == true then -- col telefono in mano ci pensa icona_tel_passo, quando lo riponi
        return
    end
    if tel.icona == nil then
        local okK, key = pcall(g.picture_load, ICONE[1][1], ICONE[1][2])
        tel.icona = if okK and type(key) == "string" then key else nil
    end
    if tel.icona == nil then
        return
    end
    local okT, id = pcall(g.phone.app_add, "assalto_operazioni", T("app_label"), tel.icona)
    if okT and type(id) == "number" then
        tel.id, tel.nome, tel.t = id, T("app_label"), 0
        log("app Operazioni sul telefono: " .. id .. ", posto preso al tentativo " .. tel.presto)
    end
end

-- l'icona dell'app, col nome nella lingua di adesso; a telefono chiuso, un passo al secondo.
-- Si toglie solo tel.id, il numero avuto da app_add: mai un altro
local function icona_tel_passo(g: any, dt: number)
    tel.t += dt
    local serve = Messaggi.sbloccata()
    if serve ~= tel.serve then -- appena sbloccata, o caricata una partita dove non c'e'
        tel.serve, tel.prove = serve, 0
    end
    if tel.t < 1 or tel.prove >= 3 then
        return
    end
    if tel.id then
        if serve and tel.nome == T("app_label") then
            return
        end
        tel.t = 0
        local okv, via, perche = pcall(g.phone.app_remove, tel.id) -- nome vecchio, o partita senza app
        if okv and (via ~= false or perche == "not_found") then
            tel.id, tel.nome = nil, ""
            log("app Operazioni tolta dal telefono")
        else
            tel.prove += 1
        end
        return
    end
    if not serve then
        return
    end
    if tel.icona == nil then
        local q = ICONE[if tel.vecchia then 2 else 1]
        local okK, key, kerr = pcall(g.picture_load, q[1], q[2])
        if not okK or type(key) ~= "string" then
            log("icona dell'app non caricata: " .. q[1] .. ": " .. tostring(key) .. " " .. tostring(kerr))
            if tel.vecchia then
                tel.prove = 3
            else
                tel.t, tel.vecchia = 0, true
            end
            return
        end
        tel.icona = key
    end
    tel.t = 0
    local okT, id, terr = pcall(g.phone.app_add, "assalto_operazioni", T("app_label"), tel.icona)
    if okT and type(id) == "number" then
        tel.id, tel.nome, tel.prove = id, T("app_label"), 0
    else
        tel.prove += 1
        if tel.prove >= 3 and not tel.vecchia then -- forse e' l'icona nuova: si prova con quella di prima
            tel.prove, tel.vecchia, tel.icona = 0, true, nil
        end
    end
    log("app Operazioni sul telefono: " .. tostring(tel.id) .. " " .. tostring(terr))
end

local function pagina_chiusa(perche: string)
    if tel.aperta then
        log("app Operazioni chiusa: " .. perche)
        tel.chiusa_t = tel_ctx.t
    end
    tel.aperta = false
    if TEL then
        pcall(TEL.screenStep, tel_ctx, nil, false)
    end
end
local function telefono_passo(dt: number)
    local g = (vise :: any).gameui
    if type(g) ~= "table" or type(g.phone) ~= "table" then
        return
    end
    local oko, aperto = pcall(g.phone.is_open)
    local chiuso = not (oko and aperto == true)
    if TEL and TEL.web then
        TEL.web.tick(orologio())
    end
    if tel.id == nil then
        if chiuso then
            icona_tel_passo(g, dt)
        end
        return
    end
    tel_ctx.t = orologio()
    if chiuso then
        pagina_chiusa("telefono chiuso")
        tel.ripiego, tel.riapri = false, nil
        icona_tel_passo(g, dt)
        return
    end
    -- riposto e ripreso in fretta il telefono puo' non risultare mai chiuso: pero' la sua schermata si rifa', e il gioco le conta
    local oks, s = pcall(g.phone.screen_state)
    local schermata = if oks and type(s) == "table" then s.home_clear_generation else nil
    if tel.aperta then
        local rifatta = schermata and tel.schermata and schermata ~= tel.schermata
        if rifatta or (TEL and TEL.away(tel_ctx, me())) then -- la pagina era su un telefono che non e' piu' in mano
            pagina_chiusa(if rifatta then "telefono riposto" else "telefono non piu' in mano")
        end
        tel.schermata = tel.schermata or schermata
    end
    local ok, aperta = pcall(g.phone.app_poll, tel.id)
    if ok and aperta == tel.id then
        if tel.aperta then
            log("app Operazioni: premuta di nuovo, e' gia' aperta")
        else
            tel.riapri = math.max(tel_ctx.t, tel.chiusa_t + 0.5) -- il gioco disegna un attimo dopo di noi: lo schermo appena ridato non si riprende subito
        end
    end
    if tel.riapri and tel_ctx.t >= tel.riapri then
        tel.aperta, tel.schermata, tel.riapri = true, schermata, nil
        log("app Operazioni aperta")
    end
    if not Messaggi.sbloccata() then -- caricata col telefono aperto una partita senza app: si toglie appena lo chiudi
        tel.aperta = false
    end
    if not TEL or (tel.aperta and TEL.broken()) then
        if tel.aperta and not tel.ripiego then -- una volta per ogni telefono aperto
            tel.ripiego = true
            log("app: la pagina non si puo' disegnare, resta l'elenco del gioco")
            pcall(scegli_covo)
        end
        tel.aperta = false
        if TEL then
            pcall(TEL.screenStep, tel_ctx, nil, false)
        end
        return
    end
    if tel.aperta then
        tasti_telefono_spenti(TEL.holdsBack(tel_ctx))
        local oki, chiudi = pcall(TEL.input, tel_ctx)
        if not oki then
            log("app: tasti: " .. tostring(chiudi))
        elseif chiudi then
            pagina_chiusa("tasto B")
        end
    end
    local p = me()
    local okd, errd = pcall(TEL.screenStep, tel_ctx, p, tel.aperta)
    if not okd then
        log("app: disegno: " .. tostring(errd))
    end
end

-- quello che la pagina del telefono legge e fa
tel_ctx = {
    t = 0,
    testo = function(k: string): string
        return T(k)
    end,
    nome = function(c: any): string
        return nome_di(c)
    end,
    log = log,
    call = function(name: string, sig: string, ...): any
        local r = table.pack(Nativi.prova(name, sig, ...))
        if not r[1] then
            return nil
        end
        return table.unpack(r, 2, r.n)
    end,
    covi = function(): { any }
        local p = me()
        local px, py = 0, 0
        if p then
            local x, y = pos(p)
            px, py = x or 0, y or 0
        end
        local l = {}
        local C = if D.intro.fase == "attivo" then introduzione.ordinato() else nil
        for _, c in introduzione.covi() do
            local suo = C ~= nil and c.nome == C.nome
            local cosa = if c.tipo then T("tipo_" .. c.tipo) .. (if DROGA[c.tipo] then "  - " .. T("droga") else "")
                elseif c.gang == "Criminali" then T("info_campo")
                elseif c.gang then T("info_base")
                else T("info_tuo")
            table.insert(l, { covo = c, nome = nome_di(c), d = dist(px, py, c.x, c.y),
                fatto = (stato_covo(c)) ~= nil, ordine = suo or nil, cosa = cosa,
                info = if suo then T("ord_titolo")
                    elseif (stato_covo(c)) ~= nil then (function()
                        local come, resta = stato_covo(c)
                        return T("info_fatto", if come == "ripulito" then T("ripulito") else T("vuoto"),
                            resta, if resta == 1 then T("giorno") else T("giorni"))
                    end)()
                    else cosa })
        end
        -- in cima quello ordinato da Hargrove, poi i covi della droga, poi gli altri; dal piu' vicino
        table.sort(l, function(a, b)
            if a.ordine ~= b.ordine then
                return a.ordine == true
            end
            if a.fatto ~= b.fatto then
                return b.fatto
            end
            local da, db = DROGA[a.covo.tipo or ""] == true, DROGA[b.covo.tipo or ""] == true
            if da ~= db then
                return da
            end
            return a.d < b.d
        end)
        return l
    end,
    op = function(): any
        return op
    end,
    in_tenuta = function(): boolean
        return in_tenuta
    end,
    -- chi guarda il telefono: nil = non si legge, e vale come Lucia
    jason = function(): boolean?
        local p = me()
        return if p then Messaggi.jason(p) else nil
    end,
    missione = function(): boolean?
        local ok, m = pcall((vise :: any).gameui.mission_flag)
        return if ok then m else nil
    end,
    -- la copertina: la ditta. Il bonifico e' vero; corse e auto sono finte, sempre le stesse per tutto il giorno
    copertina = function(): any
        local ok, t = pcall(introduzione.adesso)
        local oggi = if ok and type(t) == "number" then t // 1440 else 0
        local b = Messaggi.bonifico()
        return { quote = introduzione.fuori(), bonifico = if b then soldi(b) else nil,
            corse = 28 + oggi * 17 % 31, servizio = 5 + oggi * 7 % 4, pausa = 1 + oggi % 3 }
    end,
    pagine = function(): { string } -- vuoto: la parte nera non c'e' ancora
        local l = { if introduzione.aperti() == "tutti" then "covi" else "ordine", "chat", "grado", "paga" }
        if D.intro.fase ~= "attivo" and introduzione.aperti() == "nessuno" then
            l = if introduzione.fuori() then { "chat" } else { "chat", "grado" }
        end
        if Messaggi.whatup() then -- la chat sta in WhatUp
            table.remove(l, table.find(l, "chat"))
        end
        return l
    end,
    grado = function(): any
        local g, gradi = grado(), {}
        for i, pct in PERCENTUALE do
            gradi[i] = { nome = nome_grado(i), pct = pct }
        end
        return { gradi = gradi, ultima = soldi(Messaggi.buste(1)[1] or 0), g = g, nome = nome_grado(g), pct = PERCENTUALE[g], ops = D.ops, da = XP_GRADO[g], a = XP_GRADO[g + 1],
            poi = nome_grado(g + 1), poi_pct = PERCENTUALE[g + 1], incontro = D.prom.att ~= nil }
    end,
    paga = function(): any
        local buste = {}
        for i, n in Messaggi.buste(6) do
            buste[i] = { n = n, s = soldi(n) }
        end
        return { aspetta = D.busta > 0, ultima = if #buste > 0 then buste[#buste].s else soldi(0), buste = buste, busta = soldi(D.busta), mezzanotte = soldi(math.max(0, D.da_pagare - D.busta)), ops = D.ops }
    end,
    -- il pulsante "Chiama rinforzi": nil lontano dal covo, altrimenti { pronto, stato, riga, sotto }
    rinforzi = function(): any
        local r = Rinforzi.pagina(op)
        if r then
            r.riga = if r.stato == "rin_arrivo" and r.metri then T("rin_arrivo_m", math.floor(r.metri))
                else T(r.stato or "rin_spiega")
            r.sotto = if r.resta <= 0 then T("rin_finite")
                elseif r.attesa > 0 then T("rin_attesa", r.attesa)
                elseif r.occupata then T("rin_occupata")
                else T("rin_restano", r.resta)
        end
        return r
    end,
    chiama = function()
        Rinforzi.chiama(op)
    end,
    fase = function(): string
        return if op then dove("fase_" .. (if op.consegnato then "consegnato" else op.fase)) else ""
    end,
    spiega = function(_: any): string -- dopo la consegna
        return dove("app_spiega_consegnato")
    end,
    scegli = function(c: any)
        inizia(c)
    end,
    annulla = function()
        if op then
            termina()
        end
    end,
    -- covo ripulito e niente da consegnare: X chiude come riuscita
    solo_contanti = function(): (boolean, boolean?)
        return introduzione.solo_contanti()
    end,
    contanti = function(avvisato: boolean?)
        introduzione.contanti(avvisato)
    end,
    senza_ordine = function(): boolean
        return in_tenuta and introduzione.senza_ordine()
    end,
    solo_chat = function(): boolean
        return D.intro.fase ~= "attivo" and introduzione.aperti() == "nessuno"
    end,
    rifiuta = function()
        introduzione.rifiuta()
    end,
    contatti = Messaggi.contatti,
    chat = Messaggi.elenco,
    chat_giro = function(): string
        return D.lingua .. Messaggi.giro
    end,
    nuovi = function(chi: string?): number
        return if Messaggi.whatup() then 0 else Messaggi.nuovi(chi)
    end,
    letti = Messaggi.letti,
    -- per l'app nuova
    mappa = function(): any
        local l = {}
        for _, c in COVI do
            if not c.via then
                table.insert(l, { x = math.floor(c.x), y = math.floor(c.y) })
            end
        end
        return { x = math.floor(Baule.PUNTO.x), y = math.floor(Baule.PUNTO.y), punti = l }
    end,
    fascicolo = function(c: any): string?
        local i, n = nil, 0
        for _, v in COVI do
            n += if v.via then 0 else 1
            i = if v == c then n else i
        end
        return if i then T("web_fascicolo", i, n) else nil
    end,
    nota = function(c: any): string? -- la frase di Hargrove su quel covo, se c'e'
        local note = if TEL and TEL.note then TEL.note[D.lingua] else nil
        return if note then note[c.nome] else nil
    end,
}

local bridge = MenuBridge.new()
local page = bridge:add_menu("assalto", T("mod"), T("f4_desc"))
local voglio: { string } = {}
-- voci del menu: { id, chiave del testo }
local VOCI = { { "operazioni", "f4_elenco" }, { "covo", "f4_covo" },
    { "refurtiva", "f4_ref" }, { "grado", "f4_grado" }, { "voci", "f4_voci" } }
local ignora_fino = 0 -- appena le righe cambiano non si ascolta: una pressione doppia cadrebbe su un'altra riga
local function nuova_voce(pagina: any, id: string, testo: string, spiega: string)
    pagina:add_action(id, testo, spiega, function()
        if orologio() >= ignora_fino then
            table.insert(voglio, id)
        end
    end)
end
function introduzione.nome_voce(v: any): string -- D.muto = voci di Hargrove e Jason spente; vale per tutte le partite
    return T(if v[1] == "voci" and D.muto then "f4_voci_no" else v[2])
end
for _, v in VOCI do
    nuova_voce(page, v[1], introduzione.nome_voce(v), T(v[2] .. "_d"))
end

-- Le domande chieste da F4 restano dentro F4: le risposte sono righe in piu' nella pagina. Un elenco del gioco (GameUI.menu) aperto
-- sotto il menu di VISE si chiudeva con lo stesso B che chiude il menu, e a Luau VISE non dice se il suo menu e' aperto.
-- Una domanda alla volta. Il menu rilegge le righe ogni secondo e lascia il cursore al suo posto, quindi mai su una risposta
local SCADE = 60
local scelta: any = nil -- { nome, pagina, voci = { [id] = funzione }, t = fino a quando, chi }
local function chiudi_scelta(perche: string)
    local s = scelta
    if not s then
        return
    end
    scelta = nil
    for i = #s.pagina._items, 1, -1 do
        local id = s.pagina._items[i].id
        if s.voci[id] then
            table.remove(s.pagina._items, i)
            s.pagina._items_by_id[id] = nil
        end
    end
    ignora_fino = orologio() + 1.2
    bridge._dirty = true
    bridge:sync()
    log("domanda in F4 (" .. s.nome .. "): " .. perche)
end
-- righe: { testo, spiegazione, funzione }. dove = dopo quante voci metterle; senza, in fondo
local function apri_scelta(pagina: any, nome: string, righe: { any }, dove: number?)
    if scelta and scelta.nome == nome then -- premuta di nuovo: resta quella
        scelta.t = orologio() + SCADE
        return
    end
    chiudi_scelta("annullata, ne arriva un'altra")
    scelta = { nome = nome, pagina = pagina, voci = {}, t = orologio() + SCADE, chi = chi_ora }
    for i, r in righe do
        local id = nome .. "_" .. i
        nuova_voce(pagina, id, r[1], r[2])
        scelta.voci[id] = r[3]
        if dove then
            table.insert(pagina._items, dove + i, table.remove(pagina._items))
        end
    end
    ignora_fino = orologio() + 1.2
    bridge._dirty = true
    bridge:sync()
    log("domanda in F4 (" .. nome .. "): aperta")
end
local function scelta_passo()
    if scelta and orologio() >= scelta.t then
        chiudi_scelta("annullata, nessuna risposta")
    elseif scelta and scelta.chi and chi_ora and scelta.chi ~= chi_ora then
        chiudi_scelta("annullata, hai cambiato personaggio")
    end
end
-- lo stesso elenco di scegli_covo, sotto la sua voce
local function covi_in_f4()
    local covi, righe = covi_vicini()
    local prima, l = op, {}
    for i, testo in righe do
        l[i] = { testo, "", function()
            if i < #righe then
                inizia(covi[i])
            elseif op and op == prima then
                termina()
            end
        end }
    end
    apri_scelta(page, "elenco", l, 1)
end
-- senza covi da assaltare le voci degli assalti non si vedono ("nessuno"); con un ordine di Hargrove c'e' l'elenco, con quel covo ("uno"). Restano in _items_by_id, cosi' la lingua le riscrive lo stesso
local tutte_le_voci = table.clone(page._items)
local function voci_assalti(quali: string)
    if scelta and scelta.pagina == page then
        chiudi_scelta("annullata, le voci cambiano")
    end
    table.clear(page._items)
    for _, voce in tutte_le_voci do
        if quali == "tutti" or (voce.id ~= "covo" and (quali == "uno" or voce.id ~= "operazioni")) then
            table.insert(page._items, voce)
        end
    end
    bridge._dirty = true
    bridge:sync()
end
-- seconda pagina: cose da usare di rado. La voce "aiuto" c'e' solo quando l'introduzione aspetta il giocatore
local avanzate = bridge:add_menu("assalto_avanzate", T("mod") .. " - " .. T("f4_avanzate"), T("f4_avanzate_d"))
nuova_voce(avanzate, "zero", T("f4_zero"), T("f4_zero_d"))
local function voce_aiuto(testo: string?) -- nil la toglie
    for i, voce in avanzate._items do
        if voce.id == "aiuto" then
            table.remove(avanzate._items, i)
            break
        end
    end
    avanzate._items_by_id.aiuto = nil
    if testo then
        nuova_voce(avanzate, "aiuto", testo, T("f4_aiuto_d"))
    end
    bridge._dirty = true
    bridge:sync()
end
-- riscrive i testi del menu nella lingua di adesso: il ponte li rimanda a VISE da solo, senza ricaricare lo script
function aggiorna_menu()
    chiudi_scelta("annullata, cambia la lingua")
    page.title = MenuBridge.sanitize_text(T("mod"), 80)
    page.description = MenuBridge.sanitize_text(T("f4_desc"), 240)
    for _, v in VOCI do
        local voce = page._items_by_id[v[1]]
        voce.label = MenuBridge.sanitize_text(introduzione.nome_voce(v), 80)
        voce.description = MenuBridge.sanitize_text(T(v[2] .. "_d"), 240)
    end
    avanzate.title = MenuBridge.sanitize_text(T("mod") .. " - " .. T("f4_avanzate"), 80)
    avanzate.description = MenuBridge.sanitize_text(T("f4_avanzate_d"), 240)
    local zero = avanzate._items_by_id.zero
    zero.label = MenuBridge.sanitize_text(T("f4_zero"), 80)
    zero.description = MenuBridge.sanitize_text(T("f4_zero_d"), 240)
    introduzione.voce = nil -- la riscrive introduzione.passo
    bridge._dirty = true
    bridge:sync()
end

bridge:sync(true)

---------------------------------------------------------------- introduzione: collega assalto_intro al resto

do
    local okI, Intro = pcall(require, "@/assalto_intro")
    if not okI then
        log("introduzione non caricata: " .. tostring(Intro))
        Intro = nil
    end
    local okP, Prova = pcall(require, "@/assalto_prova")
    if not okP then
        log("primo assalto non caricato: " .. tostring(Prova))
    end
    if not okP or not Intro then
        Prova = nil
    end
    -- gli incarichi di Hargrove dopo l'introduzione e gli incontri di promozione; se uno manca resta l'elenco
    local okC, Incarichi = pcall(require, "@/assalto_incarichi")
    local okM, Promozioni = pcall(require, "@/assalto_promozioni")
    if not okC or not okM then
        log("incarichi non caricati: " .. tostring(if okC then Promozioni else Incarichi))
        Promozioni = nil
    end
    if not okC or not Prova then
        Incarichi, Promozioni = nil, nil
    end
    local ATTESA = 16 -- secondi prima di guardare la storia: con le due letture dell'introduzione, il primo messaggio arriva dopo circa 20
    local FERMA = { fase = "ferma" } -- una fase che assalto_intro non conosce: toglie quello che c'e' e non fa altro
    local ferma = false
    local attesa = ATTESA
    local letta, storia = false, false -- la bandiera della storia: letta una volta, e se dice si'
    local spiega: number? = nil -- quando il primo messaggio non parte da assalto_intro: 1 = manda prima la spiegazione, 2 = gia' data
    local pausa = 0
    local chiesto = false -- "Ricomincia da zero" premuto in questa sessione
    local zero = false
    local detto = ""

    -- assalto_intro vede i dati veri, tranne quando deve aspettare
    local dati = setmetatable({}, { __index = function(_, k)
        return if k == "intro" and ferma then FERMA else D[k]
    end })
    if Intro then
        Ordine.inizia({ log = log, chiedi = function(nome: string, firma: string, ...): any
            local ok, r = call(nome, firma, ...)
            return if ok then r else nil
        end, pos = pos, dist = dist, op = function(): any
            return op
        end, D = D, salva = salva, via_foto = function(tutto: boolean)
            if D.foto and not op then
                D.foto = nil
                salva()
            end
            if tutto then
                D.foto, D.avanzo = nil, {}
            end
        end, in_tenuta = function(): boolean
            return in_tenuta
        end, avvia = function(c: any): (string?, ...any)
            return avvia(c, true)
        end, avviso = function(k: string, ...)
            avviso(T("t_operazioni"), T(k, ...))
        end })
        local okVo, Voce = pcall(require, "@/assalto_voce")
        if okVo then
            Voce.inizia({ log = log, me = me, acceso = function(): boolean
                return not D.muto
            end })
            introduzione.voci_file = Voce
        else
            log("voci non caricate: " .. tostring(Voce))
            Voce = nil
        end
        local K = { voce = function(id: string?, h: string?): boolean
            if Voce and id then
                return Voce.parti(id, h)
            elseif Voce then
                Voce.ferma()
            end
            return false
        end, voce_passo = if Voce then Voce.passo else nil, parlante = if Voce then function(id: string): string?
            return Voce.parlante(id, T)
        end else nil, battuto = Fuori.battuto, D = dati, annuncia = Cassone.annuncia, Cassone = Cassone, ordine = Ordine, salva = salva, T = T, log = log, avviso = avviso, manda = Messaggi.manda,
            lingua = function(): string
                return D.lingua
            end,
            obiettivo = function(id: string): boolean -- mai due volte nello stesso passo: ne' dopo un filmato, ne' ricaricando
                if D.visti[id] then
                    return false
                end
                D.visti[id] = true
                salva()
                avviso(T("obiettivo"), T(id))
                return true
            end,
            percorso = function(q: any)
                call("HUD::_SET_NEW_WAYPOINT_AT_COORD", "f32,f32,f32,i32->", q.x, q.y, q.z, 0)
            end,
            posa = function()
                local c = if op then op.covo else nil
                termina(nil, true)
                local ok, x, y = call("MAP::_GET_WAYPOINT_COORDS", "->v3") -- 0, 0 se non c'e'
                if c and ok and type(x) == "number" and type(y) == "number" and dist(x, y, c.x, c.y) < 10 then -- ancora il nostro
                    call("MAP::SET_WAYPOINT_OFF", "->")
                end
            end,
            fine_riposo = function()
                if Prova then
                    Prova.comincia()
                else
                    D.intro.fase = "attivo"
                    salva()
                end
            end,
            op = function(): any
                return op
            end,
            termina = termina,
            covi = tutti_i_covi,
            chiuso = function(c: any): string?
                return (stato_covo(c))
            end,
            nome = nome_di,
            in_tenuta = function(): boolean
                return in_tenuta
            end,
            gang = function(h: string): boolean
                local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
                return ok and gang_hash()[chiave(m)] ~= nil
            end,
            nostro = Rinforzi.nostro,
            jason = Messaggi.jason,
            occupato = Baule.occupato,
            intorno = function(c: any)
                local p = me()
                if p then
                    chi_ce(p, c)
                end
            end,
            punti_base = function() -- chi non l'ha mai avuta: la roulotte. Si consegna alla Paradise Taxi, qualunque punto ci fosse prima
                local q = Prova.SPOGLIATOIO
                if not D.spogliatoio then
                    D.spogliatoio = { x = q.x, y = q.y, z = q.z }
                    log("base: spogliatoio nella roulotte")
                end
                salva()
            end,
            grado = grado,
            lista = function(): boolean
                return introduzione.lista()
            end,
            paga_detta = function(): boolean -- l'ultima consegna e' stata pagata, e Hargrove l'ha gia' scritto
                return D.busta_da ~= 1 and not Messaggi.in_coda("ris_paga_")
            end,
            in_coda = Messaggi.in_coda, scarta = Messaggi.scarta, frase = Messaggi.scegli,
            base = if Prova then Prova.CENTRO else nil }
        Intro.inizia(K)
        if Prova then
            Prova.inizia(K, Intro.attrezzi)
            introduzione.TAXI = Prova.CENTRO
        end
        if Incarichi then
            Incarichi.inizia(K, Intro.attrezzi, Promozioni)
            introduzione.luogo = if Promozioni then Promozioni.luogo else nil
        end
        introduzione.adesso = Intro.attrezzi.adesso
        Quota.inizia({ log = log, D = D, salva = salva, call = call, adesso = Intro.attrezzi.adesso, passati = Intro.attrezzi.passati,
            manda = Messaggi.manda, jason = Messaggi.jason, morto = morto })
    end

    -- Jason non ha ancora detto "Ci sto": la ditta non e' sua
    function introduzione.fuori(): boolean
        local f = D.intro.fase
        return f == "attesa" or f == "contatto" or f == "incontro"
    end
    -- Hargrove ha gia' scritto ma l'ordine non c'e' ancora
    function introduzione.senza_ordine(): boolean
        local f = D.intro.fase
        return f == "attesa" or f == "contatto" or f == "incontro" or f == "auto" or f == "registra" or f == "riposo"
            or (f == "attivo" and introduzione.aperti() == "nessuno")
    end
    -- perche' non si puo' cominciare: gli deve ancora parlare, oppure aspetta che Hargrove gli scriva
    function introduzione.perche_no(): string
        if D.intro.fase == "attivo" and D.prom.att then -- promosso: finche' non va a parlargli non arrivano ordini
            return "prima_hargrove"
        end
        local riprova = D.intro.fase == "prova" and D.inc.stato == "attesa" -- la prova e' andata male: tra qualche ora si rifa'
        return if riprova or (introduzione.senza_ordine() and not introduzione.fuori()) then "aspetta_hargrove" else "prima_hargrove"
    end
    -- operazione riuscita e tenuta ancora addosso dopo un po': Hargrove gli dice di toglierla, se no la polizia continua a ignorarlo.
    -- Una volta per operazione, ogni mezzo secondo; tolta prima, o cominciata un'altra operazione, non se ne parla
    function introduzione.favori(dt: number)
        if not introduzione.favori_t then
            return
        elseif not in_tenuta or (op and not op.consegnato) then
            introduzione.favori_t = nil
            Messaggi.scarta("ris_tenuta")
            return
        end
        introduzione.favori_t += dt
        if introduzione.favori_t >= 60 and not introduzione.favori_detto then
            introduzione.favori_detto = true
            Messaggi.manda("ris_tenuta")
        end
    end
    -- finita l'introduzione l'elenco dei covi si apre da Comandante, detto da Hargrove. Chi usava gia' la mod l'ha sempre
    function introduzione.lista(): boolean
        local P = D.prom
        return D.intro.fase == "attivo" and (D.intro.vet == 1 or not Intro or not Incarichi or Intro.spenta()
            or (grado() >= #PERCENTUALE and (P.gr or 0) >= #PERCENTUALE and not P.att))
    end
    -- "Fatto tutto" in WhatUp: come la X dell'app, ma se ha ancora refurtiva addosso o in mano glielo dice e resta aperta. Con la X si chiude lo stesso
    function introduzione.chiudi(): boolean
        local p = me()
        if not p or not op or not op.consegnato then
            return false
        end
        local tot = refurtiva_nuova(p)
        if tot == 0 and not borsone_in_mano(p) and Baule.resta(p) then -- un borsone mai contato: puo' non esserci piu', e rispondere non basterebbe mai
            log("risposta: non chiudo, c'e' un borsone mai contato")
            avviso_consegna(T("resta_dubbio"))
            return false
        elseif tot ~= 0 or borsone_in_mano(p) then
            log("risposta: non chiudo, " .. (if tot then "ha ancora refurtiva" else "la borsa non si legge"))
            avviso_consegna(if tot then (string.gsub(T("altro_borsone"), "^ +", "")) else T("borsa_illeggibile"))
            return false
        end
        termina()
        return true
    end
    function introduzione.rifiuta(): boolean -- dall'app, o rispondendo in WhatUp
        if Incarichi and Incarichi.rifiuta() then
            log("incarico rifiutato")
            return true
        end
        return false
    end
    -- il covo ordinato e non ancora cominciato, e se si puo' rifiutare: come nell'app, mai con un'operazione aperta ne' nella prima prova
    function introduzione.da_fare(): (string?, boolean)
        local c = introduzione.ordinato()
        if not c or (D.intro.fase == "prova" and D.inc.stato == "attesa") or (op and (op.covo.nome == c.nome or not op.consegnato)) then
            return nil, false
        end
        return c.nome, op == nil and Incarichi ~= nil and Incarichi.rifiutabile()
    end
    function introduzione.richiama(): boolean
        return Incarichi ~= nil and Incarichi.richiama()
    end
    -- il covo ordinato da Hargrove
    function introduzione.ordinato(): any
        if D.intro.fase == "attivo" then
            return if Incarichi then Incarichi.covo() else nil
        elseif D.intro.fase == "base" or D.intro.fase == "prova" then
            for _, c in tutti_i_covi() do
                if c.nome == D.inc.covo then
                    return c
                end
            end
        end
        return nil
    end
    -- Covo ripulito e nessuna refurtiva da consegnare: solo contanti, che sono di Jason. Se non si legge, no.
    -- Il secondo, un dubbio, che si dice prima di confermare: se n'era vista e non e' stata consegnata, c'e' un borsone mai contato, o la
    -- sua e' scesa durante l'assalto (D.minimi) e adesso ne ha di piu': puo' essere la sua ripresa, o quella del covo
    local function niente_da_consegnare(): (boolean, boolean?)
        local p = me()
        if not op or op.consegnato or (op.fase ~= "pulito" and op.fase ~= "rientro") or ferma or ritiro or not p or morto(p) then
            return false
        end
        local chi = personaggio(p)
        if chi == nil or (op.chi or chi) ~= chi or Baule.occupato() or Baule.certa(p) then
            return false
        end
        if next(D.baule) and not (D.cons and D.cons.chiusa) then -- quella di un'operazione gia' chiusa non c'entra
            return false
        end
        if not call("PED::_GET_FIRST_ENTITY_PED_IS_CARRYING", "h->h", p) then
            return false
        end
        local inv = inventario(p)
        if not inv then
            return false
        end
        local dubbio = D.vista == op.covo.nome or next(D.lasciati) ~= nil or Baule.resta(p)
        for item in REFURTIVA do
            local q, k = quantita(inv, item), tostring(item)
            if q == nil or q > (D.pagato[k] or 0) then
                return false
            end
            dubbio = dubbio or q > (D.minimi[k] or math.huge) - 1
        end
        return true, dubbio
    end
    local vista: any = nil -- l'app lo chiede a ogni disegno: si rilegge due volte al secondo
    function introduzione.solo_contanti(): (boolean, boolean?)
        if not vista or vista.op ~= op or math.abs(tick_tempo - vista.t) >= 0.5 then
            local si, dubbio = niente_da_consegnare()
            vista = { op = op, t = tick_tempo, si = si, dubbio = dubbio == true }
        end
        return vista.si, vista.dubbio
    end
    -- confermato: riuscita una volta sola, senza paga ne' busta. L'operazione e' chiusa: quello che salta fuori dopo e' suo e non si paga
    function introduzione.contanti(avvisato: boolean?)
        partita_passo()
        local si, dubbio = niente_da_consegnare()
        if not si or (dubbio and not avvisato) then
            log("solo contanti: non vale piu', c'e' qualcosa da consegnare o non si legge")
            return
        end
        local nome, f = op.covo.nome, D.intro.fase
        op.consegnato = true
        D.ops += 1
        introduzione.favori_t, introduzione.favori_detto = 0, nil
        D.cred, D.lasciati, D.minimi = nil, {}, {}
        termina()
        log("solo contanti: " .. nome .. " chiuso come riuscito, niente da pagare")
        if Prova and (f == "prova" or f == "consegna") then
            Prova.contanti() -- qui parla prova_ok
        else
            local domani = Incarichi ~= nil and Incarichi.contanti(nome)
            Messaggi.manda(if domani then "ris_contanti_1" else "ris_contanti_2")
        end
        salva()
    end
    -- quali covi si vedono e si possono assaltare: tutti, uno (quello ordinato), nessuno
    function introduzione.aperti(): string
        if D.intro.fase == "attivo" then
            return if introduzione.lista() then "tutti" elseif op or introduzione.ordinato() then "uno" else "nessuno"
        end
        return if Prova and Prova.covo() then "uno" else "nessuno"
    end
    function introduzione.covi(): { any }
        if D.intro.fase == "attivo" then
            return if introduzione.lista() then tutti_i_covi() else { introduzione.ordinato() or op and op.covo }
        end
        return { Prova and Prova.covo() }
    end
    function introduzione.permette(covo: any): boolean
        if D.intro.fase == "attivo" then
            return introduzione.lista() or (Incarichi ~= nil and Incarichi.permette(covo))
        end
        return Prova ~= nil and Prova.permette(covo)
    end

    local function in_arrivo(): boolean -- il primo messaggio e' chiesto ma non ancora mostrato
        for _, v in D.chat_coda do
            if v.id == "msg_primo" then
                return true
            end
        end
        return false
    end

    -- un'altra partita, oppure si ricomincia
    function introduzione.da_capo()
        introduzione.favori_t, introduzione.favori_detto = nil, nil
        chiudi_scelta("annullata, partita cambiata")
        ferma = false
        if Intro then
            Intro.ricomincia()
        end
        if Incarichi then
            Incarichi.scorda()
        end
        attesa, letta, storia, detto = ATTESA, false, false, ""
        spiega = if D.intro.fase == "contatto" and in_arrivo() then 1 else nil
    end

    local function azzera()
        if not Stato.azzera(D) then
            avviso(T("mod"), T("zero_no"))
            return
        end
        lascia_operazione()
        Messaggi.scorda()
        introduzione.da_capo()
        chiesto = true
        salva()
        log("ricominciato da zero")
        avviso(T("mod"), T("zero_fatto"))
    end

    local function leggi_storia()
        letta = true
        local ok1, si = call("0xD0D3FDB70A5FEE95", "u32->b", 0xA78E2E2A)
        local ok2, controllo = call("0xD0D3FDB70A5FEE95", "u32->b", 0x12345678)
        storia = ok1 and ok2 and si == true and controllo == false
        log(string.format("storia: bandiera %s, controllo %s", if ok1 then tostring(si) else "illeggibile",
            if ok2 then tostring(controllo) else "illeggibile"))
    end

    -- la conferma che manca all'introduzione, o nil
    local function aiuto(): string?
        if not Intro or ferma then
            return nil
        elseif D.intro.fase == "attesa" and not storia then -- la storia dice no: puo' dirlo il giocatore
            return "sys_domanda"
        end
        return Intro.aiuto()
    end

    local function si_o_no(nome: string, domanda: string, testo_si: string, si: () -> ())
        avviso(T("mod"), domanda)
        apri_scelta(avanzate, nome, { { T("no"), domanda, function() end }, { testo_si, domanda, si } })
    end

    function introduzione.chiedi_zero()
        si_o_no("zero", T("zero_domanda"), T("si") .. ": " .. T("f4_zero"), function()
            zero = true -- si fa al prossimo giro, e mai a meta' di un ritiro
        end)
    end

    function introduzione.aiuta()
        local a = aiuto()
        if a == "sys_domanda" then
            si_o_no("storia", T("sys_domanda"), T("si"), function()
                -- come fa assalto_intro quando la storia dice si'; non ha un comando per farlo da fuori
                if D.intro.fase == "attesa" and Messaggi.manda("msg_primo") then
                    D.intro.fase, D.intro.msg = "contatto", 1
                    introduzione.da_capo()
                    salva()
                    log("storia confermata dal giocatore")
                end
            end)
        elseif a then
            Intro.avanti()
        end
    end

    function introduzione.via(motivo: any)
        if Intro then
            Intro.scarica(motivo)
        end
    end

    function introduzione.passo(dt: number)
        if zero and not ritiro then
            zero = false
            azzera()
        end
        local fase = D.intro.fase
        ferma = false
        if fase == "attesa" then
            attesa -= dt
            ferma = attesa > 0
            if not ferma and not letta then
                leggi_storia()
            end
        elseif fase == "contatto" and in_arrivo() then -- segno e obiettivo solo dopo che il messaggio si e' visto
            ferma, pausa = true, 2
        elseif fase == "contatto" and spiega then
            pausa -= dt
            ferma = true
            if pausa <= 0 and spiega == 1 then
                spiega, pausa = 2, 7.5
                avviso(T("map_titolo"), T("map_testo"))
            elseif pausa <= 0 then
                spiega, ferma = nil, false
            end
        end
        if Incarichi and fase == "attivo" then
            Incarichi.prepara()
        end
        if Intro then
            Intro.passo(dt)
        end
        local quali = introduzione.aperti()
        if quali ~= (introduzione.voci or "tutti") then
            introduzione.voci = quali
            voci_assalti(quali)
        end
        local a = aiuto()
        if scelta and scelta.nome == "storia" and a ~= "sys_domanda" then
            chiudi_scelta("annullata, non serve piu'")
        end
        if (a or "") ~= introduzione.voce and not scelta then -- con una domanda aperta le righe non si spostano
            introduzione.voce = a or ""
            voce_aiuto(if a then T(a) else nil)
        end
        if a and detto ~= D.intro.fase .. a then -- una volta sola; chi non ha ancora finito la missione non va disturbato
            detto = D.intro.fase .. a
            if a ~= "sys_domanda" then
                avviso(T("mod"), T("aiuto_passo", T(a)))
            elseif chiesto then
                avviso(T("mod"), T(a) .. " " .. T("aiuto_domanda"))
            end
        end
    end
end

local function obbedisci(w: string, p: string)
    local x, y, z = pos(p)
    if x == nil then
        return
    end
    local risposta = scelta and scelta.voci[w]
    if risposta then
        chiudi_scelta("risposta: " .. scelta.pagina._items_by_id[w].label)
        risposta(x, y, z) -- dove sei quando rispondi
    elseif (w == "operazioni" and introduzione.aperti() == "nessuno") or (w == "covo" and introduzione.aperti() ~= "tutti") then -- premuta prima che la voce sparisse
        avviso(T("t_operazioni"), T(introduzione.perche_no()))
    elseif w == "operazioni" then
        covi_in_f4()
    elseif w == "zero" then
        introduzione.chiedi_zero()
    elseif w == "aiuto" then
        introduzione.aiuta()
    elseif string.sub(w, 1, 5) == "covo_" then
        local c = COVI[tonumber(string.sub(w, 6)) or 0]
        if c and not c.via then
            inizia(c)
        end
    elseif w == "covo" then
        table.insert(D.covi, { nome = "Covo " .. (#D.covi + 1), n = #D.covi + 1, mio = true, x = x, y = y, z = z })
        salva()
        avviso(T("mod"), T("covo_aggiunto"))
    elseif w == "refurtiva" then
        local tot = refurtiva_nuova(p)
        avviso(T("t_refurtiva"), if tot then T("refurtiva_addosso", soldi(tot), if op and op.pct then op.pct else PERCENTUALE[grado()]) else T("borsa_illeggibile"))
    elseif w == "voci" then
        D.muto = if D.muto then nil else true
        if introduzione.voci_file then
            introduzione.voci_file.ferma() -- la battuta in corso va avanti col sottotitolo
        end
        salva()
        aggiorna_menu()
        avviso(T("mod"), T(if D.muto then "f4_voci_no" else "f4_voci"))
    elseif w == "grado" then
        local g = grado()
        avviso(T("mod"), T("grado_info", nome_grado(g), D.ops, PERCENTUALE[g], soldi(D.da_pagare - D.busta)) .. (if D.busta > 0 then " " .. T("app_busta", soldi(D.busta)) .. "." else ""))
    end
end

---------------------------------------------------------------- prompt alla base

local pr_testo = ""
local pr_t = 0
local function prompt_passo(p: string, px: number, py: number, dt: number)
    pr_t += dt
    if pr_t >= 1 then -- il gioco puo' toglierli da solo: si rimettono
        pr_t = 0
        if pr_spog and not Prompt.exists(pr_spog) then
            pcall(Prompt.remove, pr_spog)
            pr_spog = nil
        end
        if pr_cass and not Prompt.exists(pr_cass) then
            pcall(Prompt.remove, pr_cass)
            pr_cass = nil
        end
    end
    local S = D.spogliatoio
    if S and dist(px, py, S.x, S.y) < 25 and not Cassone.armi.tasto() and not Cassone.poltrona.tasto() then -- mai insieme a quelli delle armi e della poltrona
        local testo = if in_tenuta then T("pr_togli") else T("pr_metti")
        if pr_spog == nil then
            pr_spog = Prompt.at(S.x, S.y, S.z + 1.0, testo)
            pr_testo, pr_t = testo, 0
        elseif pr_testo ~= testo then
            pcall(Prompt.set_text, pr_spog, testo)
            pr_testo = testo
        end
        if pr_spog and Prompt.pressed(pr_spog) then
            if in_tenuta then
                togli_tenuta()
            else
                metti_tenuta(p)
            end
        end
    elseif pr_spog then
        pcall(Prompt.remove, pr_spog)
        pr_spog = nil
    end
    -- il baule dell'Impaler, nell'officina
    local C = Baule.DEPOSITO
    local vicino = dist(px, py, C.x, C.y)
    if vicino < 25 and Baule.ripiego() and not Cassone.rottame.occupato() and not Cassone.rottame.lasciato then
        if pr_cass == nil then
            Cassone.testo = if vicino < 6 then Cassone.scritta(p) else T("pr_deposita")
            pr_cass = Prompt.at(C.x, C.y, C.z + 1.0, Cassone.testo)
            pr_t = 0
        elseif pr_t == 0 and vicino < 6 then -- una volta al secondo
            local testo = Cassone.scritta(p)
            if testo ~= Cassone.testo then
                Cassone.testo = testo
                pcall(Prompt.set_text, pr_cass, testo)
            end
        end
        if pr_cass and Prompt.pressed(pr_cass) then
            deposita(p)
        end
    elseif pr_cass then
        pcall(Prompt.remove, pr_cass)
        pr_cass = nil
    end
end

---------------------------------------------------------------- icone sulla mappa: la base (sullo spogliatoio) e la Paradise Taxi

local icone: { [string]: any } = {} -- [base | taxi] = { id, x, y, testo, stile }
local icona_t, icona_cosa = 5, ""
local icona_errore = false
local function via_icona(chi: string)
    if icone[chi] then
        pcall(GameUI.remove_blip, icone[chi].id)
        icone[chi] = nil
    end
end

-- lo scudo della roulotte e il taxi dell'officina (chiesto dall'utente, 30/12); finche' un disegno non e' pronto, o se il gioco lo rifiuta, resta la casa
local DISEGNI: { [string]: any } = {
    base = { nome = "assalto_cassettone", prove = 0, immagine = function(): any
        return Cassone.icone("mappa")
    end },
    taxi = { nome = "north_fort_law_taxi", prove = 0, immagine = function(): any
        return Cassone.icone("taxi_mappa")
    end },
}
local function stile_icona(chi: string, leggi: boolean): number
    local mappa, q = (GameUI :: any).map, DISEGNI[chi]
    if leggi then
        q.prove += 1 -- anche se la game_ui e' vecchia e non ha "map": se no l'altra icona aspetterebbe per sempre
    end
    if leggi and type(mappa) == "table" and mappa.sprite and mappa.style then
        local stile: any = nil
        local ok, disegno, perche = pcall(function(): (any, any)
            return mappa.sprite(q.nome, q.immagine())
        end)
        if ok and disegno then
            ok, stile, perche = pcall(mappa.style, q.nome, { parent = vise.joaat("BLIP_STYLE_SAFEHOUSE"), sprite = disegno, size = 1.25 })
            if not ok then
                stile, perche = nil, stile
            end
        elseif not ok then
            perche = disegno
        end
        q.stile = stile
        if stile then
            log("mappa: disegno pronto: " .. chi)
        elseif q.prove == 6 then
            log("mappa: disegno non riuscito, resta la casa: " .. chi .. " " .. tostring(perche))
        end
    end
    return q.stile or vise.joaat("BLIP_STYLE_SAFEHOUSE")
end

-- prima le icone, poi gli stili, poi i disegni
local function via_mappa()
    local mappa = (GameUI :: any).map
    for chi, q in DISEGNI do
        via_icona(chi)
        if type(mappa) == "table" and q.prove > 0 then
            pcall(mappa.remove_style, q.nome)
            pcall(mappa.remove_sprite, q.nome)
        end
    end
end

-- dove vanno: { x, y, z, testo }. La Paradise Taxi da quando Jason accetta l'offerta, per sempre; la roulotte da quando gli serve
local SOCIO = { auto = true, registra = true, riposo = true, base = true, prova = true, consegna = true, attivo = true }
local function posti(): { [string]: any }
    local l: { [string]: any } = {}
    local B, P = D.spogliatoio, introduzione.TAXI
    if P and (if D.intro.vet == 1 then B ~= nil else SOCIO[D.intro.fase]) then
        if B and dist(B.x, B.y, P.x, P.y) < 60 then
            P, B = B, nil
        end
        l.taxi = { P.x, P.y, P.z, "Paradise Taxi" }
    end
    if B then
        l.base = { B.x, B.y, B.z, T("mappa_base") }
    end
    return l
end
local function icona_a_posto(chi: string, q: any, stile: number)
    local i = icone[chi]
    if i then
        local ok, x, y = call("MAP::GET_BLIP_COORDS", "i32->v3", i.id)
        if not ok then
            return -- non si sa: si riprova dopo, senza metterne un'altra
        end
        local c_e = type(x) == "number" and type(y) == "number" and dist(x, y, i.x, i.y) < 2
        if c_e and q and dist(q[1], q[2], i.x, i.y) < 1 and i.testo == q[4] and i.stile == stile then
            return
        end
        if c_e then
            via_icona(chi)
        else
            icone[chi] = nil -- gia' tolta dal gioco: quel numero non e' piu' nostro
        end
    end
    if not q then
        return
    end
    local ok, id, perche = pcall(GameUI.blip, { coords = { q[1], q[2], q[3] }, style = stile, text = q[4] } :: any)
    if ok and type(id) == "number" then
        icone[chi] = { id = id, x = q[1], y = q[2], testo = q[4], stile = stile }
        log("icona sulla mappa: " .. chi)
    elseif not icona_errore then
        icona_errore = true
        log("icona non messa: " .. tostring(if ok then perche else id))
    end
end
-- ogni 5 secondi, e subito quando comincia un'altra fase: il gioco toglie le icone quando carica una partita, e il numero puo' passare a un'altra
local function icona_passo(dt: number)
    icona_t += dt
    if icona_t < 5 and icona_cosa == D.intro.fase then
        return
    end
    icona_t, icona_cosa = 0, D.intro.fase
    local l = posti()
    local turno: string? = nil -- leggere un disegno e' lungo: uno per volta, quello provato meno
    for chi, q in DISEGNI do
        if l[chi] and q.stile == nil and q.prove < 6 and (not turno or q.prove < DISEGNI[turno].prove) then
            turno = chi
        end
    end
    for chi, q in DISEGNI do
        if l[chi] and q.stile == nil and q.prove == 0 and chi ~= turno then
            icona_t = 5 -- il suo primo turno e' al prossimo tick
        else
            icona_a_posto(chi, l[chi], if l[chi] then stile_icona(chi, chi == turno) else 0)
        end
    end
end

---------------------------------------------------------------- giro principale

local rotto = 0
local sano = 0 -- secondi dall'ultimo errore
local lento = 0
local scopri_t: number? = 0
local casa_errore: any = nil
local messaggi_errore: any = nil
local consegna_errore: any = nil
local introduzione_errore: any = nil
vise.on_tick(function(dt: number)
    tick_tempo += dt
    if introduzione.voci_file then
        introduzione.voci_file.controlla()
    end
    if rotto >= 5 then
        pcall(Messaggi.via) -- i messaggi di Hargrove non restano a Lucia: a ogni giro, finche' riesce
        return
    end
    local ok, err = pcall(function()
        bridge:poll()
        if not vise.native.available() then
            return
        end
        GameUI.update()
        if Nativi.ferme() then -- senza queste non si sa piu' chi c'e' e dove: tutto resta com'e'. Si puo' solo annullare
            if not introduzione.riavvia then
                introduzione.riavvia = true
                log("una funzione indispensabile e' ferma: serve riavviare il gioco")
                avviso(T("t_operazioni"), T("riavvia"))
            end
            pcall(Messaggi.via) -- non si sa piu' se c'e' Lucia: a ogni giro, finche' riesce
            pcall(Cassone.poltrona.via)
            table.clear(voglio)
            return
        end
        prenota_tel()
        local p = me()
        if not p then
            return
        end
        partita_passo() -- prima di tutto: se hai caricato un'altra partita, vale quello che c'era li'
        chi_passo(p)
        if chi_ora and not introduzione.detto then -- a ogni caricamento, a che punto e': cosi' il log lo dice subito
            introduzione.detto = true
            log(string.format("storia: fase %s, passo %s, riposo %d minuti, covo %s, tenuta %s", tostring(D.intro.fase), tostring(D.inc.stato),
                D.intro.rip or 0, tostring(D.inc.covo or "nessuno"), if in_tenuta then "addosso" else "no"))
        end
        scelta_passo()
        while #voglio > 0 do
            obbedisci(table.remove(voglio, 1), p)
        end
        local px, py, pz = pos(p)
        if px == nil then
            return
        end
        ritiro_passo(p, dt)
        Cassone.segui(p, px, py :: number, tick_tempo, morto(p))
        local oka, erra = pcall(Cassone.arredo.passo, px, py :: number, dt)
        if not oka and Cassone.arredo.errore ~= tostring(erra) then
            Cassone.arredo.errore = tostring(erra)
            log("arredo: errore: " .. tostring(erra))
        end
        local okr, errr = pcall(Cassone.rottame.passo, p, px, py :: number, dt)
        if not okr and Cassone.rottame.errore ~= tostring(errr) then
            Cassone.rottame.errore = tostring(errr)
            log("rottame: errore: " .. tostring(errr))
        end
        prompt_passo(p, px, py :: number, dt)
        icona_passo(dt)
        local okm, mf = pcall(function() return (vise :: any).gameui.mission_flag() end)
        local missione = okm and mf == true
        local okc, errc = pcall(Casa.passo, p, px, py :: number, dt,
            -- in lotta solo vicino al covo: chi torna a casa ad assalto cominciato trova i vicini tranquilli lo stesso (utente, 30/12)
            not (op and (op.fase == "pronti" or op.fase == "assalto") and dist(px, py :: number, op.covo.x, op.covo.y) < 170) and not missione, missione)
        if not okc and errc ~= casa_errore then
            casa_errore = errc
            log("base: errore: " .. tostring(errc))
        end
        Fuori.passo(p, op, dt)
        if op then
            op_passo(p, px, py :: number, pz :: number, dt)
        elseif okm and mf == false and Messaggi.jason(p) == true then
            Ordine.guarda(p, px, py :: number)
        end
        local libero = okm and mf == false -- non leggibile = in missione
        for nome, fai in { baule = Baule.passo, busta = Busta.passo, quota = function(h: string, _x: any, _y: any, t: number, l: boolean)
            Quota.passo(h, t, l)
        end } :: { [string]: any } do
            local okb, errb = pcall(fai, p, px, py, dt, libero)
            if not okb and errb ~= consegna_errore then
                consegna_errore = errb
                log(nome .. ": errore: " .. tostring(errb))
            end
        end
        local oka2, erra2 = pcall(Cassone.armi.passo, p, px, py :: number, pz :: number, dt, libero) -- dopo la busta: vede se c'e' il suo tasto
        if not oka2 and Cassone.armi.errore ~= tostring(erra2) then
            Cassone.armi.errore = tostring(erra2)
            log("armi: errore: " .. tostring(erra2))
        end
        local okp, errp = pcall(Cassone.poltrona.passo, p, px, py :: number, pz :: number, dt, libero)
        if not okp and Cassone.poltrona.errore ~= tostring(errp) then
            Cassone.poltrona.errore = tostring(errp)
            log("poltrona: errore: " .. tostring(errp))
            pcall(Cassone.poltrona.via) -- mai seduto per sempre
        end
        local okv, errv = pcall(Cassone.veicoli.passo, dt, p)
        if not okv and Cassone.veicoli.errore ~= tostring(errv) then
            Cassone.veicoli.errore = tostring(errv)
            log("veicoli: errore: " .. tostring(errv))
        end
        local okr, errr = pcall(Rinforzi.passo, p, op, px, py :: number, pz :: number, dt, missione)
        if not okr then
            log("rinforzi: errore: " .. tostring(errr))
            pcall(Rinforzi.guasto)
        end
        local v = Rinforzi.pagina(op)
        local okm1, errm1 = pcall(Messaggi.arrivo, if op then op.covo.nome else nil, v ~= nil and v.pronto and v.resta == Rinforzi.MASSIMO and not op.sparato and libero, function(): boolean
            local oks, m = call("ENTITY::GET_ENTITY_SPEED", "h->f32", p)
            return oks and type(m) == "number" and m < 8 and Messaggi.jason(p) == true
        end, dt)
        if not okm1 and errm1 ~= messaggi_errore then
            messaggi_errore = errm1
            log("messaggi: errore: " .. tostring(errm1))
        end
        local okg, errg = pcall(Messaggi.passo, p, dt, libero)
        if not okg and errg ~= messaggi_errore then
            messaggi_errore = errg
            log("messaggi: errore: " .. tostring(errg))
        end
        -- gli errori di assalto_intro li conta lui: dopo cinque si spegne da solo e gli assalti vanno avanti
        local oki, erri = pcall(introduzione.passo, dt)
        if not oki and erri ~= introduzione_errore then
            introduzione_errore = erri
            log("introduzione: errore: " .. tostring(erri))
        end
        telefono_passo(dt)
        vestizione_passo(p, dt)
        giubbotto_passo(p, dt)
        giubbotto.armadio.passo(p, dt, libero)
        lento += dt
        if lento >= 0.5 then
            lento = 0
            mezzanotte()
            -- mai mentre l'introduzione aspetta la consegna, parte il messaggio di Jason o il gioco toglie i pezzi
            if op and op.chiudi and D.intro.fase ~= "consegna" and not ritiro and not Baule.occupato() then
                introduzione.credito()
                termina(nil, true)
            end
            lingua_dal_gioco()
            scopri_t = (scopri_t or 0) + 1
            if (op == nil or op.consegnato) and scopri_t >= 6 then
                scopri_t = 0
                pcall(scopri, p)
            end
            -- la polizia ti lascia stare in tenuta o in operazione (fino alla consegna), mai nelle missioni della storia
            local mia = op ~= nil and not op.consegnato and not op.ripresa and op.chi == chi_ora -- non quella dell'altro
            introduzione.favori(0.5)
            Scudo.passo(p, op, (in_tenuta or mia) and not missione, px, py :: number, 0.5)
        end
    end)
    if ok then
        sano += dt
        if sano >= 60 then -- un minuto senza errori: si riparte da zero
            rotto = 0
        end
    else
        rotto += 1
        sano = 0
        log("errore: " .. tostring(err))
        if rotto == 5 then -- lo script si ferma qui: niente resta acceso nel gioco
            log("troppi errori: mi fermo fino al prossimo caricamento")
            pcall(Scudo.spegni)
            pcall(Rinforzi.via, "errore")
            pcall(Casa.via)
            pcall(Baule.via)
            pcall(Busta.via)
            pcall(Cassone.poltrona.via)
            pcall(Cassone.arredo.via)
            pcall(Cassone.armi.via)
            pcall(Cassone.rottame.via)
            pcall(introduzione.via, "errore")
            avviso(T("mod"), T("fermata"))
        end
    end
end)

vise.on_unload(function(motivo: any)
    if TEL and TEL.web then
        pcall(TEL.web.unload)
    end
    if motivo ~= "shutdown" then -- a gioco che si chiude le funzioni del gioco non rispondono piu'
        pcall(Baule.via)
        pcall(Busta.via)
        pcall(Cassone.poltrona.via)
        pcall(Cassone.arredo.via)
        pcall(Cassone.armi.via)
        pcall(Cassone.rottame.via)
        pcall(Messaggi.via)
        pcall(via_mappa)
        pcall(Casa.via)
        if blip_covo then
            pcall(GameUI.remove_blip, blip_covo)
        end
    end
    pcall(Rinforzi.via, motivo)
    if introduzione.voci_file then -- e' di VISE, non del gioco: anche quando si chiude
        pcall(introduzione.voci_file.ferma)
    end
    if TEL and motivo ~= "shutdown" then -- app aperta: lo schermo torna al telefono
        pcall(TEL.giveBack, tel_ctx)
    end
    if tel.id then
        pcall((vise :: any).gameui.phone.app_remove, tel.id)
        tel.id = nil
    end
    pcall(introduzione.via, motivo)
    pcall(Prompt.remove_all)
    if motivo ~= "shutdown" then
        pcall(Scudo.spegni)
    end
end)

riprendi_op()
log(string.format(VERSIONE .. " pronto (%s): %d operazioni, grado %s", D.lingua, D.ops, nome_grado(grado())))
