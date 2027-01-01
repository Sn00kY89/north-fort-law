--!strict
-- Quello che la mod mette nella roulotte di Balsero: l'armadietto della tenuta (posto e modello scelti dall'utente in gioco, 30/12). Fino alla 0.6 stava
-- nell'officina della Paradise Taxi, con una cassaforte nostra: adesso li' si consegna e basta (assalto_rottame.luau), e la paga sta nella cassaforte
-- DEL GIOCO che c'e' nella roulotte (assalto_busta.luau). Si mette quando Jason si avvicina e si toglie quando se ne va o lo script si scarica.
-- Gli altri mobili (armadio delle armi, poltrona) si aggiungono con M.aggiungi.
-- VISE::_CREATE_OBJECT non da' il riferimento, quindi si cerca per modello prima e dopo averlo chiesto. Se non arriva, il tasto c'e' lo stesso.
-- K = trasloco() (l'avviso a chi viene dalla 0.6), log, Cassone (cerca, togli, sistema), esiste, casa() (si consegna in officina), spostato() (lo spogliatoio ha cambiato posto), D, salva
local M: any = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'
local K: any = nil

M.ARMADIO = { nome = "armadietto", modello = "0xBE5C4E13D5DF45FE", x = -2677.70, y = 589.10, z = 3.02, yaw = -92 } -- vise-validate: model-hash (prop_am_locker_02b)
local MOBILI: { any } = { M.ARMADIO }
-- un mobile in piu': q.se() dice se adesso ci deve essere (assalto_armi.luau)
function M.aggiungi(q: any)
    for i, m in MOBILI do
        if m.nome == q.nome then
            MOBILI[i] = q
            return
        end
    end
    table.insert(MOBILI, q)
end
-- la base e' una sola per tutti, qui (deciso dall'utente, 30/12)
M.SPOGLIATOIO = { x = -2678.66, y = 589.13, z = 4.044 } -- davanti alle ante dell'armadietto
local VICINO, LONTANO, ASPETTA, PROVE = 60, 90, 60, 3 -- metri; metri; secondi per un oggetto chiesto; richieste a testa

local stato: { [string]: any } = {} -- [nome] = { h, morente, prove }
local chiesto: string? = nil -- quello che deve arrivare: mai due insieme
local attesa, ritmo, primo = 0, 0, 1 -- primo: da quale mobile si comincia

function M.inizia(k: any)
    K = k
end
-- il mobile e' al suo posto
function M.c_e(nome: string): boolean
    local s = stato[nome]
    return s ~= nil and s.h ~= nil and K.esiste(s.h)
end
local function lontano(ax: number, ay: number, bx: number, by: number): number
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end
local function via(q: any)
    local s = stato[q.nome]
    if s and s.forse and not s.h then -- chiesto e arrivato quando Jason era gia' via
        s.h = (K.Cassone.cerca(q, q.modello, 1.0))
        s.forse = if s.h or chiesto ~= q.nome then nil else true
    end
    if s and s.h then
        s.morente, s.h = s.h, nil
    end
    if s and s.morente then -- il gioco puo' toglierlo dopo un po': si ripete finche' c'e'
        if K.esiste(s.morente) then
            K.Cassone.togli(s.morente)
        else
            s.morente = nil
        end
    end
end
-- come il cancello dell'officina (assalto_casa.luau)
local function uno(q: any, px: number, py: number)
    local s = stato[q.nome] or { prove = 0 }
    stato[q.nome] = s
    if s.morente then
        if K.esiste(s.morente) then
            K.Cassone.togli(s.morente)
            return
        end
        s.morente = nil
    end
    if s.h then
        if K.esiste(s.h) then
            return
        end
        s.h = nil
    end
    local h, guardato = K.Cassone.cerca(q, q.modello, 1.0) -- anche quello rimasto da un caricamento
    if h then
        s.h, s.prove, s.forse = h, 0, nil
        if chiesto == q.nome then
            chiesto, attesa = nil, 0
        end
        K.Cassone.sistema(h, q)
        Nativi.prova("ENTITY::_SET_ENTITY_FULLY_LOOTED", "h,b->", h, true) -- per il gioco non c'e' niente da prendere ne' da scassinare
        K.log("arredo: " .. q.nome .. " al suo posto")
    elseif guardato and not chiesto and attesa <= 0 and s.prove < PROVE and lontano(px, py, q.x, q.y) > 1.5 then -- mai addosso a Jason
        if K.Cassone.annuncia then
            K.Cassone.annuncia("arredo", "VISE::_CREATE_OBJECT")
        end
        local ok, si = Nativi.prova("VISE::_CREATE_OBJECT", "u64,v3,b->i32", q.modello, q.x, q.y, q.z, false)
        if ok and si == 1 then
            s.prove += 1
            s.forse = true
            chiesto, attesa = q.nome, ASPETTA -- puo' arrivare tardi: chiederlo di nuovo subito ne farebbe due
            if s.prove == PROVE then
                K.log("arredo: " .. q.nome .. " chiesto " .. s.prove .. " volte")
            end
        else -- il gioco e' occupato: tra poco
            attesa = 5
            if not s.detto then
                s.detto = true
                K.log("arredo: " .. q.nome .. " rifiutato, riprovo: " .. tostring(si))
            end
        end
    end
end

local trasloca = false
-- lo spogliatoio c'e' da quando comincia il primo assalto, o da quando l'officina e' casa; quello di prima trasloca da solo
local function base_fissa()
    local D, B = K.D, M.SPOGLIATOIO
    local S = D.spogliatoio
    if if S then lontano(S.x, S.y, B.x, B.y) < 0.5 else not K.casa() then
        return
    end
    trasloca = S ~= nil or trasloca -- c'era gia', in officina o altrove: glielo si dice, una volta
    D.spogliatoio = { x = B.x, y = B.y, z = B.z }
    K.salva()
    K.spostato()
    K.log("arredo: base nella roulotte")
end

function M.passo(px: number, py: number, dt: number)
    base_fissa()
    if trasloca and K.Cassone.calma() then -- non durante il caricamento, dove non si legge
        trasloca = false
        K.trasloco()
    end
    ritmo += dt
    if ritmo < 0.5 then
        return
    end
    attesa = math.max(0, attesa - ritmo)
    ritmo = 0
    if attesa <= 0 and chiesto then -- non e' arrivato: tocca prima all'altro
        chiesto, primo = nil, primo % #MOBILI + 1
    end
    for i = 0, #MOBILI - 1 do
        local q = MOBILI[(primo - 1 + i) % #MOBILI + 1]
        local d = lontano(px, py, q.x, q.y)
        if d > LONTANO or not K.D.spogliatoio or q.se and not q.se() then
            via(q)
            if stato[q.nome] then
                stato[q.nome].prove = 0
            end
        elseif d < VICINO then
            uno(q, px, py)
        end
    end
end
-- un'altra partita: gli oggetti restano buoni, si ricercano
function M.scorda()
    chiesto, attesa = nil, 0
end
function M.via()
    for _, q in MOBILI do
        local s = stato[q.nome]
        if s and not s.h and s.forse then
            s.h, s.forse = (K.Cassone.cerca(q, q.modello, 1.0, true)), nil
        end
        via(q)
    end
    stato, chiesto, attesa = {}, nil, 0
end

return M
