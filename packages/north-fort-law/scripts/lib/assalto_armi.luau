--!strict
-- L'armadio delle armi nella roulotte di Balsero (posto e modello scelti dall'utente in gioco, 30/12): apre la pagina dell'armeria del gioco con la
-- funzione che Homestead (di seven, 0.6.0 o piu' nuovo) offre alle altre mod. Uno script non puo' chiamare una DLL: lo fa NorthFortLawArmadio.asi, e
-- con lui ci si parla con vise.events. Senza quel plugin, senza Homestead o con uno vecchio non c'e' niente: ne' mobile, ne' tasto, ne' avvisi.
-- Qui non si toccano armi, inventario o salvataggi, e Jason non si sposta: si chiede la pagina, una volta per pressione.
-- K = log, T, Prompt, calmo() (il mondo non si sta caricando), sua() (la base c'e'), occupato() (assalto, vestiti o un altro tasto nostro),
-- cede() (toglie il tasto della tenuta: mai due insieme)
local M: any = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'
local K: any = nil

local CHIEDI, APRI = "north_fort_law:armadio_chiedi", "north_fort_law:armadio_apri"
local STATO, ESITO = "north_fort_law:armadio_stato", "north_fort_law:armadio_esito"

-- Il davanti: metri dal centro del mobile lungo il suo asse Y. Letto dal log di Homestead con lo stesso modello (30/12): mobile a -1438.477, 2992.729,
-- 14.238 girato di 91,05 gradi, tasto sul davanti a x -1438.163, z 15.287, Jason a x -1437.47. Se in gioco il davanti fosse dall'altra parte: togliere il meno
local DAVANTI = -0.314
local ALTO = 1.05 -- metri: il tasto, dal piede del mobile
local LONTANO, INTORNO = 90, 6 -- metri: da qui si chiede se Homestead c'e'; da qui lo stato, piu' spesso
local PASSO, LARGO, MARGINE = 1.8, 0.9, 0.3 -- metri davanti e di lato: Homestead vuole Jason entro 3; margine per non far tremare il tasto
local RADO, SPESSO = 5, 0.5 -- secondi tra due domande
local MUTO, FRESCO = 15, 2 -- secondi: senza risposte il plugin non c'e'; per il tasto serve una risposta recente
local APERTURA, PAUSA = 6, 2 -- secondi: se la pagina non si apre il tasto torna; dopo un rifiuto

M.MOBILE = { nome = "armadio delle armi", modello = "0x42A09BDAE086DA20", x = -2673.10, y = 590.60, z = 3.02, yaw = 90 } -- vise-validate: model-hash (prop_am_ld_gunlocker_01a)
do -- come gli altri mobili: yaw in gradi, in senso antiorario; l'asse Y del mobile e' (-sin, cos)
    local q = M.MOBILE
    local a, verso = math.rad(q.yaw), if DAVANTI < 0 then -1 else 1
    M.FRONTE = { x = q.x - math.sin(a) * DAVANTI, y = q.y + math.cos(a) * DAVANTI, z = q.z + ALTO, -- il centro del davanti
        vx = -math.sin(a) * verso, vy = math.cos(a) * verso } -- verso chi lo guarda
end

local gettoni: { number } = {} -- gli ascolti di vise.events
local adesso, ritmo, pausa, controllo = 0, 0, 0, 0
local R: any = nil -- l'ultima risposta: { homestead, stato, quando }
local chiesta: any = nil -- la pagina chiesta: { t, esito, aperta }
local prompt: number? = nil
local piedi = false
local detto: boolean? = nil

local function scrivi(t: string)
    K.log("armi: " .. t)
end
local function via_prompt()
    if prompt then
        pcall(K.Prompt.remove, prompt)
        prompt = nil
    end
end
local function manda(nome: string, dati: any)
    if #gettoni == 2 then
        pcall((vise :: any).events.emit, nome, dati)
    end
end

function M.inizia(k: any)
    K = k
    local E = (vise :: any).events
    if type(E) ~= "table" or type(E.on) ~= "function" or type(E.emit) ~= "function" then
        return
    end
    local function ascolta(nome: string, fai: (any) -> ())
        local ok, g = pcall(E.on, nome, function(q: any)
            if type(q) == "table" and q.v == 1 then
                fai(q)
            end
        end)
        if ok and type(g) == "number" then
            table.insert(gettoni, g)
        end
    end
    ascolta(STATO, function(q: any)
        if type(q.homestead) ~= "boolean" or type(q.stato) ~= "number" then
            return
        end
        R = { homestead = q.homestead, stato = q.stato, quando = adesso }
        if detto ~= q.homestead then
            detto = q.homestead
            scrivi(if q.homestead then "Homestead c'e', ponte " .. string.sub(tostring(q.ponte), 1, 20) else "Homestead manca, o e' prima della 0.6.0: niente armadio")
        end
    end)
    ascolta(ESITO, function(q: any)
        if chiesta and chiesta.esito == nil then
            chiesta.esito = q.presa == true
        end
    end)
end

-- il plugin risponde e Homestead ha le due funzioni: per il mobile (assalto_arredo.luau)
local function c_e(): boolean
    return R ~= nil and R.homestead and adesso - R.quando < MUTO
end
M.MOBILE.se = c_e
-- il nostro tasto si vede
function M.tasto(): boolean
    return prompt ~= nil
end

local function davanti(px: number, py: number, pz: number): boolean
    local F, m = M.FRONTE, if prompt then MARGINE else 0
    local dx, dy = px - F.x, py - F.y
    local avanti, lato = dx * F.vx + dy * F.vy, dx * F.vy - dy * F.vx
    return avanti > 0 and avanti < PASSO + m and math.abs(lato) < LARGO + m and math.abs(pz - F.z) < 1.2
end
local function a_piedi(p: string): boolean
    local ok, si = Nativi.prova("PED::IS_PED_ON_FOOT", "h->b", p)
    local okv, dentro = Nativi.prova("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false)
    local okf, filmato = Nativi.prova("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b")
    return ok and si == true and okv and dentro == false and okf and filmato == false
end
-- dopo la pressione: finche' la pagina e' aperta, o deve ancora aprirsi, niente tasto
local function segui(dt: number)
    local q = chiesta
    q.t += dt
    if q.esito == false then
        chiesta, pausa = nil, PAUSA
        scrivi("richiesta rifiutata")
    elseif R.stato == 2 then
        if not q.aperta then
            q.aperta = true
            scrivi("pagina aperta")
        end
    elseif q.aperta then
        chiesta = nil
        scrivi("pagina chiusa")
    elseif q.t >= APERTURA then
        chiesta = nil
        scrivi("la pagina non si e' aperta (" .. (if q.esito then "richiesta presa: vedi homestead.log" else "nessuna risposta") .. ")")
    end
end

-- a ogni giro, dopo gli altri tasti. libero = si legge che non c'e' una missione della storia
function M.passo(p: string, px: number, py: number, pz: number, dt: number, libero: boolean)
    adesso += dt
    local F = M.FRONTE
    local d = math.sqrt((px - F.x) ^ 2 + (py - F.y) ^ 2)
    if d > LONTANO or not K.sua() then
        via_prompt()
        chiesta, ritmo = nil, 0
        return
    end
    ritmo -= dt
    if d < INTORNO then
        ritmo = math.min(ritmo, SPESSO)
    end
    if ritmo <= 0 then
        ritmo = if d < INTORNO then SPESSO else RADO
        manda(CHIEDI, nil)
        piedi = d < INTORNO and c_e() and a_piedi(p)
    end
    if not c_e() then
        via_prompt()
        chiesta = nil
        return
    end
    pausa = math.max(0, pausa - dt)
    if chiesta then
        segui(dt)
    end
    if chiesta or pausa > 0 or R.stato ~= 1 or adesso - R.quando > FRESCO or not (libero and piedi and davanti(px, py, pz) and K.calmo()) or K.occupato() then
        via_prompt()
        return
    end
    controllo += dt
    if controllo >= 1 then -- il gioco puo' toglierlo da solo
        controllo = 0
        if prompt and not K.Prompt.exists(prompt) then
            via_prompt()
        end
    end
    if not prompt then
        K.cede()
        prompt = K.Prompt.at(F.x, F.y, F.z, K.T("pr_armi"))
    end
    if prompt and K.Prompt.pressed(prompt) then
        via_prompt()
        chiesta = { t = 0 }
        scrivi("chiesta la pagina")
        manda(APRI, { F.x, F.y, F.z, px, py, pz })
    end
end
-- caricata un'altra partita: Homestead e' lo stesso, il mobile resta
function M.scorda()
    via_prompt()
    chiesta, pausa, piedi = nil, 0, false
    if R then
        R.stato = 0
    end
end
function M.via()
    M.scorda()
    for _, g in gettoni do
        pcall((vise :: any).events.off, g)
    end
    gettoni, R = {}, nil
end

return M
