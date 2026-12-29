--!strict
-- Quello che sta fermo nell'officina della Paradise Taxi: la cassaforte con la paga e l'armadietto dello
-- spogliatoio (posizioni e modelli scelti dall'utente in gioco, 28/12). La refurtiva si consegna nell'Impaler (assalto_rottame.luau). Si mettono quando Jason si avvicina, uno alla volta, e si tolgono quando se ne va o lo script si
-- scarica. VISE::_CREATE_OBJECT non da' il riferimento, quindi si cerca per modello prima e dopo averlo chiesto.
-- Tasti e soldi non sono qui: assalto.luau (deposito), assalto_busta.luau (paga). Se un oggetto non arriva, il tasto c'e' lo stesso.
-- K = log, Cassone (cerca, togli, sistema), esiste, casa() (si consegna in officina), spostato() (lo spogliatoio ha cambiato posto), D, salva
local M: any = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'
local K: any = nil

M.CASSAFORTE = { nome = "cassaforte", modello = "0x2801CE58677FBCA4", x = -2380.10, y = 485.50, z = 2.35, yaw = 118 } -- vise-validate: model-hash (prop_am_rob_safe_reinforced_medium_01a)
M.ARMADIO = { nome = "armadietto", modello = "0xBE5C4E13D5DF45FE", x = -2377.70, y = 485.60, z = 2.35, yaw = -153 } -- vise-validate: model-hash (prop_am_locker_02b)
local MOBILI = { M.CASSAFORTE, M.ARMADIO }
-- quello che c'era al posto dell'armadietto: si nasconde finche' c'e' lui. Mai mettere mobili sulla soglia della serranda: il gioco li crede fuori e a
-- serranda chiusa non li disegna (visto in gioco il 29/12, e FORCE_ROOM_FOR_ENTITY non cambia niente)
local INGOMBRI = {
    { x = -2377.20, y = 486.01, z = 2.35, modello = "0x95E30352DF423AE3" }, -- vise-validate: model-hash (prop_am_box_cardboard_13a)
    { x = -2377.74, y = 485.67, z = 2.35, modello = "0xE26BFDD0E4D9B9F8" }, -- vise-validate: model-hash (prop_am_bin_04a)
}
local sgombro = false
-- la base e' una sola per tutti, qui (deciso dall'utente, 28/12)
M.SPOGLIATOIO = { x = -2377.80, y = 486.56, z = 3.374 } -- davanti alle ante dell'armadietto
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
-- come il cancello dell'officina (assalto_casa.luau)
local function sgombera(si: boolean)
    if sgombro == si then
        return
    end
    sgombro = si
    local bene = true
    for _, q in INGOMBRI do
        local ok
        if si then
            ok = Nativi.severa("ENTITY::CREATE_MODEL_HIDE", "v3,f32,u64,b,b->", q.x, q.y, q.z, 0.8, q.modello, false, false)
        else
            ok = Nativi.severa("ENTITY::REMOVE_MODEL_HIDE", "v3,f32,u64,b->", q.x, q.y, q.z, 0.8, q.modello, false)
        end
        bene = bene and ok
    end
    K.log("arredo: scatola e bidone " .. (if si then "tolti" else "rimessi") .. (if bene then "" else ", RIFIUTATO"))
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

-- lo spogliatoio c'e' da quando l'officina e' casa
local function base_fissa()
    local D, B = K.D, M.SPOGLIATOIO
    local S = D.spogliatoio
    if if S then lontano(S.x, S.y, B.x, B.y) < 0.5 else not K.casa() then
        return
    end
    D.spogliatoio = { x = B.x, y = B.y, z = B.z }
    K.salva()
    K.spostato()
    K.log("arredo: base alla Paradise Taxi")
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
        -- l'armadietto c'e' da quando c'e' lo spogliatoio: chi comincia la storia si veste li' prima della prima consegna
        if d > LONTANO or not (K.casa() or q == M.ARMADIO and K.D.spogliatoio) then
            via(q)
            if stato[q.nome] then
                stato[q.nome].prove = 0
            end
            if q == M.ARMADIO then
                sgombera(false) -- tornando si richiede: il gioco puo' averli ricaricati
            end
        elseif d < VICINO and (q ~= M.ARMADIO or sgombro or K.Cassone.calma()) then -- mai mentre il mondo si carica
            if q == M.ARMADIO then
                sgombera(true)
            end
            uno(q, px, py)
        end
    end
end
-- un'altra partita: gli oggetti restano buoni, si ricercano
function M.scorda()
    chiesto, attesa = nil, 0
    sgombera(false) -- il mondo ricaricato puo' averli rimessi: si richiede appena e' calmo
end
function M.via()
    for _, q in MOBILI do
        local s = stato[q.nome]
        if s and not s.h and s.forse then
            s.h, s.forse = (K.Cassone.cerca(q, q.modello, 1.0, true)), nil
        end
        via(q)
    end
    sgombera(false)
    stato, chiesto, attesa = {}, nil, 0
end

return M
