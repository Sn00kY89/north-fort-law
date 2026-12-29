--!strict
-- Un criminale fuori combattimento vale come un caduto, anche se e' vivo. Conta solo se dura; se si rialza torna in piedi.
-- Si riconosce dalla vita e dalla caduta, con le soglie di Kerosene (peds::isDown): chi nasce ha circa 150 di vita, chi e' messo fuori
-- gioco resta quasi sempre a 6-10. Le funzioni che sembrano fatte apposta NON si chiamano mai: TASK::IS_PED_IN_WRITHE ha bloccato e chiuso
-- il gioco il 25/12, IS_PED_FATALLY_INJURED e IS_PED_DEAD_OR_DYING lo bloccavano a Kerosene, le altre (IS_PED_INCAPACITATED,
-- _IN_DOWNED_MOTION_STATE, WAS_PED_KNOCKED_OUT, _IS_PED_LYING_DOWN, prese) non hanno un uso provato su persone qualunque.
-- NON SI RICONOSCONO: chi si arrende, chi e' tenuto in una presa o ammanettato, chi e' a terra con piu' di 20 di vita senza che il gioco lo
-- dica in caduta. Per quelli l'assalto resta aperto. DA VEDERE IN GIOCO: la vita dopo pugni, presa alle spalle e coltello (righe "gang").
local M = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'

local RITMO = 1.5 -- secondi tra due letture della stessa persona
local PRIMA = 1 -- secondi da quando la si vede: prima potrebbe non essere ancora caricata
local LONTANO = 70 -- metri da Jason: oltre non si legge e resta com'era. L'elenco dei vicini del gioco non ci arriva
-- feriti a terra che il gioco non dice in caduta: a Mariana County 2 due con 48 e 50 di vita, fermi da un minuto, tenevano aperto l'assalto (27/12)
-- vita; secondi letti di fila senza sparare ne' muoversi, e se risulta che combatte ancora con Jason
local VITA_FERITO, IMMOBILE, IMMOBILE_LOTTA = 60, 30, 45
local VITA_GIU, VITA_CADUTA = 20, 100 -- Kerosene: fino alla prima e' giu', fino alla seconda se e' anche in caduta
local FERMO = 0.5 -- metri al secondo
-- secondi che deve durare: vita quasi finita; in caduta e ferito; in caduta con tanta vita (pugni); vita quasi finita ma risulta che combatte
local TIENE, TIENE_CADUTA, TIENE_PUGNI, TIENE_LOTTA = 3, 4.5, 8, 10
local RIGHE = 40

local K: any = nil -- log, annuncia, morto, esiste, metri(a, b), dal(h, covo)
local noti: { [string]: any } = {} -- [criminale] = { i, letta, morto, giu, t, fuori, lotta, letto, nato, visto, mosso, vita, umano, visto_su, dice, presa }
local quanti, righe = 0, 0
local ora, ritmo = 0, 0
local op_ora: any = nil
local io: string? = nil

function M.inizia(k: any)
    K = k
end

local function n(nome: string, firma: string, ...): any
    K.annuncia("fuori", nome)
    local ok, r = Nativi.prova(nome, firma, ...)
    return if ok then r else nil
end
local function si_no(b: any): string
    return if b == nil then "?" elseif b then "si" else "no"
end
-- caricata, vicina, una persona: solo cosi' le si chiede altro
local function leggibile(h: string, s: any): boolean
    if ora - s.nato < PRIMA or not io or not K.esiste(h) or K.metri(h, io) > LONTANO then
        return false
    end
    if s.umano == nil and n("ENTITY::GET_ENTITY_TYPE", "h->u32", h) == 1 then
        s.umano = n("PED::IS_PED_HUMAN", "h->b", h)
    end
    return s.umano == true
end

local function leggi(h: string, s: any)
    local passati = math.min(ora - s.letto, 2 * RITMO)
    s.letto = ora
    s.morto = K.morto(h)
    local come, segni
    if s.morto then
        s.giu, s.fuori = false, false
        come, segni = "morto", ""
    elseif not leggibile(h, s) then
        return
    else
        s.letta, s.visto = true, ora
        local vita = n("ENTITY::GET_ENTITY_HEALTH", "h->i32", h)
        local cade = n("PED::IS_PED_RAGDOLL", "h->b", h)
        local spara = n("PED::IS_PED_SHOOTING", "h->b", h)
        local lotta = n("PED::IS_PED_IN_COMBAT", "h,h->b", h, io)
        local passo = n("ENTITY::GET_ENTITY_SPEED", "h->f32", h)
        if spara == true or lotta == true then
            s.lotta = ora
        end
        if spara == true or type(passo) == "number" and passo >= FERMO then
            s.mosso = ora
        end
        s.immobile = if s.mosso == ora then 0 else (s.immobile or 0) + passati -- solo il tempo in cui lo si legge: da lontano non si sa
        s.vita = vita
        local serve: number?, immobile = nil, false
        if type(vita) == "number" and spara ~= true then
            local fermo = type(passo) ~= "number" or passo < FERMO
            if vita <= VITA_GIU and fermo then
                serve = if cade == true or lotta ~= true then TIENE else TIENE_LOTTA
            elseif vita <= VITA_CADUTA and cade == true then
                serve = TIENE_CADUTA
            elseif cade == true and fermo and lotta ~= true then
                serve = TIENE_PUGNI
            elseif vita <= VITA_FERITO and fermo and s.immobile >= (if lotta == true then IMMOBILE_LOTTA else IMMOBILE) then
                serve, immobile = 0, true
            end
        end
        local era = s.giu
        s.giu = serve ~= nil
        if s.giu and not immobile and not era and s.visto_su and K.metri(h, io :: string) < 3 then -- pugni e prese possono non lasciare ferite: si ricorda di chi era
            s.presa = true
        end
        s.visto_su = s.visto_su or not s.giu
        s.t = if not s.giu then 0 elseif era then s.t + passati else 0
        s.fuori = serve ~= nil and s.t >= serve
        come = if s.fuori then "fuori combattimento" elseif s.giu then "giu', aspetto" else "in piedi"
        segni = string.format(" | vita %s, cade %s, spara %s, combatte %s, passo %s", tostring(vita), si_no(cade), si_no(spara), si_no(lotta),
            if type(passo) == "number" then string.format("%.1f", passo) else "?")
    end
    if come ~= s.dice then
        local prima = s.dice
        s.dice = come
        if righe < RIGHE and (prima or come ~= "in piedi") then -- chi e' in piedi quando lo si vede non si scrive
            righe += 1
            K.log(string.format("gang %d: %s%s; combatteva %s", s.i, come, segni, if s.lotta then string.format("%.0f s fa", ora - s.lotta) else "mai"))
        end
    end
end

local function di(h: string): any
    local s = noti[h]
    if not s then
        quanti += 1
        s = { i = quanti, t = 0, letto = ora, nato = ora, morto = K.morto(h), giu = false, fuori = false }
        noti[h] = s
    elseif not s.morto and K.esiste(h) and (ora - s.letto >= RITMO or K.morto(h)) then
        leggi(h, s)
    end
    return s
end

-- a ogni giro, prima dell'operazione. Con un'operazione nuova si ricomincia; quelli di prima si ricordano fino ad allora
function M.passo(p: string, op: any, dt: number)
    io = p
    ora += dt
    if not op then
        return
    end
    if op ~= op_ora then
        op_ora, noti, quanti, righe = op, {}, 0, 0
    end
    ritmo += dt
    if ritmo < RITMO then
        return
    end
    ritmo = 0
    for h, s in noti do
        if not s.morto then
            di(h)
        end
    end
end

-- morto, o fuori combattimento da qualche secondo
function M.battuto(h: string): boolean
    local s = di(h)
    return s.morto or s.fuori
end
-- morto, o giu' all'ultima lettura: non gli si spara
function M.giu(h: string): boolean
    local s = di(h)
    return s.morto or s.giu
end
-- appena vista, non ancora letta: non si sa se e' in piedi
function M.ignota(h: string): boolean
    local s = di(h)
    return not s.letta and not s.morto and ora - s.nato < 5
end
-- vivi ma giu': gli agenti che ce l'hanno con loro si fermano
function M.a_terra(): { string }
    local l = {}
    for h, s in noti do
        if s.giu and K.esiste(h) then
            table.insert(l, h)
        end
    end
    return l
end
function M.adesso(): number
    return ora
end
-- quanti messi giu' vivi, ancora li' intorno, non si sono piu' letti da `da` in poi: lontano da Jason uno puo' essersi rialzato
function M.da_rileggere(op: any, da: number, covo: any): number
    local l = {}
    for _, elenco in { op.nemici or {}, op.intorno or {} } do
        for h, come in elenco do
            l[h] = l[h] or come == "caduto"
        end
    end
    for h in op.corpi or {} do
        l[h] = true
    end
    local quante = 0
    for h, giu in l do
        local s = giu and noti[h]
        if s and not s.morto and s.fuori and (s.visto or -1) < da and K.esiste(h) and K.dal(h, covo) < 120 then
            quante += 1
        end
    end
    return quante
end
-- secondi da quando non spara e non si muove, per quanto si e' visto
function M.fermo(h: string): number
    local s = di(h)
    return ora - (s.mosso or s.nato)
end
-- per il log
function M.descrivi(l: { string }): string
    local t = ""
    for i = 1, math.min(5, #l) do
        local s = di(l[i])
        t ..= string.format("; gang %d vita %s%s", s.i, tostring(s.vita), if s.visto then string.format(", letto %.0f s fa", ora - s.visto) else ", mai letto")
    end
    return t
end
-- c'era nell'ultimo assalto: se si rialza dopo, non e' la gang che torna
function M.noto(h: string): boolean
    return noti[h] ~= nil
end
function M.ucciso(h: string, p: string): boolean
    return K.esiste(h) and K.metri(h, p) <= LONTANO and n("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "h,h,b,b->b", h, p, true, true) == true
end
function M.da_lui(h: string, p: string): boolean
    return noti[h] ~= nil and noti[h].presa == true or M.ucciso(h, p)
end

return M
