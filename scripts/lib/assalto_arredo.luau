--!strict
-- Quello che sta fermo nell'officina della Paradise Taxi: il cassettone dove si deposita la refurtiva e la cassaforte con la paga (posizioni e
-- modelli scelti dall'utente in gioco, 28/12). Si mettono quando Jason si avvicina, uno alla volta, e si tolgono quando se ne va o lo script si
-- scarica. Come il cassettone della roulotte: VISE::_CREATE_OBJECT non da' il riferimento, quindi si cerca per modello prima e dopo averlo chiesto.
-- Tasti e soldi non sono qui: assalto.luau (deposito), assalto_busta.luau (paga). Se un oggetto non arriva, il tasto c'e' lo stesso.
-- K = log, Cassone (cerca, togli, sistema), esiste, casa() (si consegna in officina), spostato() (lo spogliatoio ha cambiato posto), D, salva
local M: any = {}
local Nativi = require("assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'
local K: any = nil

M.CASSETTONE = { nome = "cassettone", modello = "0x00ABBC79801C9987", x = -2371.70, y = 481.50, z = 2.35, yaw = -152 } -- vise-validate: model-hash
M.CASSAFORTE = { nome = "cassaforte", modello = "0x2801CE58677FBCA4", x = -2380.10, y = 485.50, z = 2.35, yaw = 118 } -- vise-validate: model-hash (prop_am_rob_safe_reinforced_medium_01a)
local MOBILI = { M.CASSETTONE, M.CASSAFORTE }
-- la base e' una sola per tutti, qui (deciso dall'utente, 28/12): prima lo spogliatoio e il cassettone si mettevano dove si voleva, da F4
M.SPOGLIATOIO = { x = -2369.183, y = 485.453, z = 3.374 }
M.trasloco = nil -- vero: ce l'aveva da un'altra parte, e va detto
local CENTRO = { x = -2375, y = 484 }
local VICINO, LONTANO, ASPETTA, PROVE = 60, 90, 60, 3 -- metri; metri; secondi per un oggetto chiesto; richieste a testa

local stato: { [string]: any } = {} -- [nome] = { h, morente, prove }
local chiesto: string? = nil -- quello che deve arrivare: mai due insieme
local attesa, ritmo, primo = 0, 0, 1 -- primo: da quale mobile si comincia

function M.inizia(k: any)
    K = k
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

-- le partite con la base messa altrove passano a quella fissa. Prima dell'officina (nell'introduzione) chi non ne ha una resta senza
local function base_fissa()
    local D, B = K.D, M.SPOGLIATOIO
    local S = D.spogliatoio
    if not D.cassettone and not D.consegna and (if S then lontano(S.x, S.y, B.x, B.y) < 0.5 else not K.casa()) then
        return
    end
    local V = S or D.cassettone
    if V and lontano(V.x, V.y, CENTRO.x, CENTRO.y) > 60 and K.casa() then
        M.trasloco = true
    end
    D.cassettone, D.consegna = nil, nil
    if S or K.casa() then
        D.spogliatoio = { x = B.x, y = B.y, z = B.z }
    end
    K.salva()
    K.spostato()
    K.log("arredo: base alla Paradise Taxi" .. (if V then ", prima era a " .. math.floor(V.x) .. ", " .. math.floor(V.y) else ""))
end

function M.passo(px: number, py: number, dt: number)
    base_fissa()
    ritmo += dt
    if ritmo < 0.5 then
        return
    end
    attesa = math.max(0, attesa - ritmo)
    ritmo = 0
    if attesa <= 0 and chiesto then -- non e' arrivato: tocca prima all'altro
        chiesto, primo = nil, primo % #MOBILI + 1
    end
    local d = lontano(px, py, CENTRO.x, CENTRO.y)
    for i = 0, #MOBILI - 1 do
        local q = MOBILI[(primo - 1 + i) % #MOBILI + 1]
        if d > LONTANO or not K.casa() then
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
