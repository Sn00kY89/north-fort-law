-- Un assalto ordinato da Hargrove non scade: comincia quando il giocatore si mette la tenuta, senza app. Fino ad allora silenzio. Chi lo ordina (oggi assalto_prova.luau, poi gli incarichi) chiama M.passo
-- a ogni giro finche' torna true; se non si puo' aprire si riprova in silenzio, e vicino al covo si dice che cosa manca.
-- M.guarda va chiamata a ogni fotogramma finche' l'operazione non e' aperta: se il giocatore, gia' in tenuta, spara li' un attimo prima, il covo l'ha ripulito lui.
-- K = log, chiedi, avvia(covo) -> nil se l'operazione e' aperta, se no la chiave del testo che dice perche' no, e che cosa ci va dentro; op(), pos(h), dist, avviso(chiave, ...), via_foto(tutto) (si dimentica la lettura della borsa; tutto = anche la roba rimasta), in_tenuta()
-- D, salva(). D.rinuncia = il covo che ha annullato a mano: non si riapre lontano finche' non si rimette la tenuta, nemmeno ricaricando
-- M.ultimo = { nome, t }: l'ultimo assalto posato prima di sparare, per non ripetere subito avviso e percorso
local M: any = {}
local K: any = nil

local QUI, VIA = 120, 250 -- metri dal covo: si dice che cosa manca, una volta per visita; piu' lontano la visita e' finita
local VICINO = 400 -- metri: qui si prova a ogni giro. Il covo comincia a 170, la roba e' piu' dentro
local RITMO, ANNULLATA = 2, 30 -- secondi: tra due prove; dopo che il giocatore l'ha annullata

local SUBITO = 250 -- metri: piu' vicino non si aspetta nemmeno che il messaggio sia stato letto
local SPARO = 120 -- metri dal covo

local S: any = {} -- { nome, attesa, ferma, aperta, perche, detto, nuda, x, y, sparato }
local function rinuncia(nome: string?)
    if K.D.rinuncia ~= nome then
        K.D.rinuncia = nome
        K.salva()
    end
end

function M.inizia(k: any)
    K = k
end
function M.scorda()
    S, M.ultimo = {}, nil
end
function M.nuovo() -- si riprova dopo l'attesa
    M.scorda()
    rinuncia(nil)
end
function M.chiudi() -- l'ordine e' finito: la prossima volta la borsa si legge da capo
    M.nuovo()
    K.via_foto(true)
end
function M.tolta() -- si e' tolto la tenuta prima di sparare: si torna ad aspettare
    S.aperta, S.ferma = nil, nil
    rinuncia(nil)
end
function M.guarda(p: string, px: number, py: number)
    if S.x and not S.sparato and K.in_tenuta() and K.dist(px, py, S.x, S.y) < SPARO and K.chiedi("PED::IS_PED_SHOOTING", "h->b", p) == true then
        S.sparato = true
        K.log("ordine: spara al covo prima che l'operazione sia aperta, " .. S.nome)
    end
end
local function fermo(p: string): boolean -- a piedi, o in un'auto ferma; se non si legge no
    if K.chiedi("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false) == false then
        return true
    end
    local v = K.chiedi("ENTITY::GET_ENTITY_SPEED", "h->f32", p)
    return type(v) == "number" and v < 2
end
function M.sparato(covo: any): boolean
    return S.nome == covo.nome and S.sparato == true
end
-- la tenuta era gia' addosso quando l'ordine e' arrivato: vale come se l'avesse annullato, parte rimettendosela o andando al covo
function M.addosso(covo: any)
    rinuncia(covo.nome)
end
-- covo = quello ordinato; pausa = si sta ancora leggendo il messaggio. true: l'operazione e' aperta
-- solo_vicino = si apre solo a meno di 250 metri, a piedi o da fermo (o se ha gia' sparato li')
function M.passo(covo: any, p: string, dt: number, pausa: boolean, solo_vicino: boolean?): boolean
    if S.nome ~= covo.nome then
        S = { nome = covo.nome, attesa = 0, x = covo.x, y = covo.y }
    end
    local o = K.op()
    if o and o.covo.nome == covo.nome then
        S.aperta, S.perche, S.detto, S.sparato = true, nil, nil, nil
        return true
    end
    if S.aperta then -- chiusa dal giocatore prima di sparare: l'ordine resta
        S.aperta, S.ferma = nil, ANNULLATA
        rinuncia(covo.nome)
    end
    S.nuda = if K.in_tenuta() then nil else (S.nuda or 0) + dt
    if S.nuda and S.nuda >= 1.5 then -- una lettura sola potrebbe essere sbagliata
        S.ferma = nil
        rinuncia(nil)
        K.via_foto(false) -- anche quella delle partite salvate prima, letta senza tenuta
    end
    if S.ferma then -- anche vicino al covo: l'ha appena annullata lui
        S.ferma -= dt
        if S.ferma > 0 then
            return false
        end
        S.ferma, S.attesa = nil, 0
    end
    S.attesa -= dt
    local x, y = K.pos(p)
    if not x then
        return false
    end
    local d = K.dist(x, y, covo.x, covo.y)
    local vicino = d < VICINO
    if d > VIA then
        S.detto = nil
    end
    if solo_vicino and K.in_tenuta() and not S.sparato and (d >= SUBITO or not fermo(p)) then
        return false
    end
    if K.D.rinuncia == covo.nome and not vicino then -- fa altro: ricomincia rimettendosi la tenuta, o andando al covo
        return false
    end
    if pausa and d >= SUBITO or S.attesa > 0 and not vicino then
        return false
    end
    S.attesa = RITMO
    local r = table.pack(K.avvia(covo))
    local perche = r[1]
    if not perche then
        S.aperta, S.perche = true, nil
        rinuncia(nil)
        K.log("ordine: operazione aperta da sola, " .. covo.nome)
        return true
    end
    if perche ~= S.perche then
        S.perche = perche
        K.log("ordine: non si apre ancora, " .. perche)
    end
    if d < QUI and not S.detto then
        S.detto = true
        K.avviso(table.unpack(r, 1, r.n))
    end
    return false
end

return M
