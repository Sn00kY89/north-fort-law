--!strict
-- "Call for backup" in the Operazioni app: somebody phones the police about the shots at the hideout.
-- One patrol car of ours with two officers drives to the hideout, they get out and fight the gang. With no road around,
-- or if the car cannot be had, they come running from out of sight. The player never gets stars and is never a target; the game's own officers are
-- never touched here (see assalto_scudo).
-- Tried in game and dropped: a wanted level on a gang member (refused: level 0, no incident) and
-- LAW::_REQUEST_POLICE_SPAWN_AT_COORDS (sends nobody without stars).
-- Everything runs in small steps from M.passo, called every tick; every wait has a time limit.
local NpcDirector = require("npc_director")

local M = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'

M.MASSIMO = 3 -- chiamate per operazione
M.PAUSA = 60 -- secondi tra due chiamate
M.VICINO = 170 -- il pulsante c'e' solo entro questa distanza dal covo

-- Police Buffalo Classic (chiesta dall'utente il 27/12; modello e veste dai dati di Kerosene). Prima era la Stanier: 0xBF0A70C52349C98F, 0x8BDE041C
local AUTO, AUTO_VESTE = "0x4A107770FE63D53A", 0x1FD2CC6C -- vise-validate: model-hash
-- Chi arriva: i due uomini di Hargrove. Se per il gioco non sono poliziotti (la polizia li prenderebbe per criminali), o il gioco non li crea, la
-- squadra tattica; se no l'agente di sempre. Lo si chiede al gioco con il primo creato, e vale finche' lo script resta caricato
local SQUADRE = { "s_m_m_dirtycops_01", "s_m_x_aa_lightarmoredswat_00", "0x48FA43A3052A9F80" } -- vise-validate: model-hash
local quale, provata = 1, false
local scartate: { [string]: boolean } = {} -- il gioco ha detto che non sono poliziotti: non si riprovano
local STILE_GUIDA = 1074528293
local VUOTO = string.rep("\0", 16)
local LONTANO = 150 -- oltre questa distanza dal giocatore si toglie la nostra pattuglia, a operazione finita
local SICURO = 12 -- GET_SAFE_COORD_FOR_PED: niente interni, niente acqua (come Kerosene)
local TIRO, LEGA = 45, 24 -- metri: un criminale piu' lontano non e' un bersaglio; da Jason, oltre si smette di sparare e si torna

local K: any = nil -- funzioni e dati di assalto.luau
local cast: any = nil
local giro: any = nil -- l'ultimo tick: { p, op, x, y, z, d }
local turno: any = { op = nil, n = 0 } -- chiamate fatte in questa operazione
local pausa = 0
local stato: string? = nil -- quello che scrive la pagina
local sq: any = nil -- la chiamata in corso e la nostra pattuglia
local occhio: any = nil -- per il log: chi arriva dopo la chiamata
local chiesto_modello = false
local escluse: { [string]: boolean } = {} -- auto e agenti dello stesso modello che c'erano gia': mai nostri
local da_togliere: { any } = {} -- { h, tipo, prove, colpi, nostra }
local COLPI = 6 -- prove per togliere la volante, una ogni mezzo secondo: in gioco insistere non e' mai servito
local Veicoli = require("@/assalto_veicoli") -- ritrova quello che si chiede al gioco
local GameUI = require("game_ui")

---------------------------------------------------------------- base

local function n(name: string, sig: string, ...): (boolean, any, any, any)
    if K.annuncia then
        K.annuncia("rinforzi", name)
    end
    return Nativi.prova(name, sig, ...)
end

local function log(t: string)
    K.log("rinforzi: " .. t)
end

local function dist(x1: number, y1: number, x2: number, y2: number): number
    return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end

local function agente(): string
    return NpcDirector.resolve_model_hash(SQUADRE[quale]) or "0x48FA43A3052A9F80" -- vise-validate: model-hash
end
-- la squadra di adesso non va bene: la prossima. false = erano finite
local function altra_squadra(perche: string): boolean
    log(SQUADRE[quale] .. ": " .. perche)
    if quale >= #SQUADRE then
        return false
    end
    quale += 1
    return true
end

-- a ogni chiamata: una squadra saltata solo perche' il gioco non l'aveva creata si riprova
local function prima_squadra()
    for i, nome in SQUADRE do
        if not scartate[nome] then
            if i < quale then
                quale, provata = i, false
            end
            return
        end
    end
end

local function chiave(h: any): string
    return (string.gsub(string.gsub(string.lower(tostring(h)), "^0x", ""), "^0+", ""))
end

local function modello(h: string): string
    local ok, m = n("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
    return if ok then chiave(m) else ""
end

local function in_auto(h: string): boolean
    local ok, si = n("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", h, false, false, false)
    return ok and si == true
end

local function combatte(chi: string, contro: string): boolean
    local ok, si = n("PED::IS_PED_IN_COMBAT", "h,h->b", chi, contro)
    return ok and si == true
end

local function lontano_da(h: string, x: number, y: number): number
    local a, b = K.pos(h)
    return if a then dist(a, b, x, y) else math.huge
end

-- il nodo stradale piu' vicino a un punto (come nel vecchio script, provato in gioco): direzione in radianti
local nodo_pos, nodo_dir = buffer.create(32), buffer.create(16)
local function strada(x: number, y: number, z: number): any
    buffer.fill(nodo_pos, 0, 0)
    buffer.fill(nodo_dir, 0, 0)
    local ok, si = n("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", "v3,buf,buf,i32->b", x, y, z, nodo_pos, nodo_dir, 1)
    if not ok or si ~= true then
        return nil
    end
    local q = { x = buffer.readf32(nodo_pos, 0), y = buffer.readf32(nodo_pos, 4), z = buffer.readf32(nodo_pos, 8),
        h = buffer.readf32(nodo_dir, 0) }
    if q.x ~= q.x or q.y ~= q.y or q.z ~= q.z or q.h ~= q.h then
        return nil
    end
    return q
end

-- verso dove guarda la telecamera (dalla telecamera al giocatore), senza dipendere da gradi o radianti
local function sguardo(g: any): (number?, number?)
    local ok, cx, cy = n("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
    local dx: number, dy: number = 0, 0
    if ok and type(cx) == "number" then
        dx, dy = g.x - cx, g.y - cy
    end
    local l = math.sqrt(dx * dx + dy * dy)
    if l < 0.5 then -- prima persona
        local okf, fx, fy = n("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", g.p)
        if not okf or type(fx) ~= "number" then
            return nil
        end
        dx, dy, l = fx, fy :: number, math.max(0.01, math.sqrt(fx * fx + fy * fy))
    end
    return dx / l, dy / l
end
-- una prova al volo
local function in_vista(g: any, x: number, y: number, bordo: number?): boolean -- bordo = il coseno: 0.5 sono 60 gradi per lato
    local dx, dy = sguardo(g)
    if not dx then
        return false
    end
    local ax, ay = x - g.x, y - g.y
    return (dx * ax + dy * ay) / (math.max(0.01, math.sqrt(ax * ax + ay * ay))) > (bordo or 0.5)
end

local function modello_pronto(): boolean
    if not chiesto_modello then
        chiesto_modello = true
        n("STREAMING::REQUEST_MODEL", "u64->", AUTO)
    end
    local ok, si = n("STREAMING::HAS_MODEL_LOADED", "u64->b", AUTO)
    return ok and si == true
end

-- il modello si lascia solo quando il gioco non deve piu' creare niente
local function lascia_modello()
    if not chiesto_modello or sq then
        return
    end
    if Veicoli.recente("rinforzi", AUTO) then
        return
    end
    chiesto_modello = false
    n("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", AUTO)
end

local function auto_vuota(h: string): boolean
    for posto = -1, 2 do
        local ok, g = n("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", h, posto)
        if not ok or K.esiste(g) then
            return false
        end
    end
    return true
end

local function e_nostro(h: string): boolean
    if sq then
        for _, a in sq.agenti do
            if a.h == h then
                return true
            end
        end
    end
    return false
end

-- gia' dei nostri, o in lista per essere tolto
local function nostra(h: string): boolean
    if e_nostro(h) or (sq ~= nil and sq.auto == h) then
        return true
    end
    for _, e in da_togliere do
        if e.h == h then
            return true
        end
    end
    return false
end
-- gli agenti del nostro modello attorno al punto che non sono gia' nostri e non c'erano gia'
local function agenti_li(q: any, raggio: number): { string }
    local l = {}
    for _, c in Veicoli.lista(q, raggio, giro and giro.p) or {} do
        if not escluse[c.h] and not nostra(c.h) then
            table.insert(l, c.h)
        end
    end
    return l
end

---------------------------------------------------------------- i segni sulla mappa

-- un segno per agente (uno solo se sono in auto). In questa versione del gioco un segno attaccato a una persona non si vede (nota di Leonida
-- Patrol): se ne mette uno nel punto e lo si sposta
local segni: { [string]: number } = {}
local segni_rifatti = 0
local segni_no: { [string]: number } = {} -- risposte "no" di fila, per agente
local function togli_segni(tranne: { [string]: boolean }?)
    for h, id in segni do
        if not (tranne and tranne[h]) then
            segni[h], segni_no[h] = nil, nil
            pcall(GameUI.remove_blip, id)
        end
    end
end
local function segni_passo()
    local s = sq
    local vuole: { [string]: boolean } = {}
    if s and (s.fase == "guida" or s.fase == "scende" or s.fase == "assalto" or s.fase == "congedo") then
        local in_macchina = false
        for _, a in s.agenti do
            if not a.caduto and K.esiste(a.h) then
                local dentro = in_auto(a.h)
                if not (dentro and in_macchina) then
                    vuole[a.h] = true
                end
                in_macchina = in_macchina or dentro
            end
        end
    end
    togli_segni(vuole)
    for h in vuole do
        local x, y, z = K.pos(h)
        if not x then
            continue
        end
        local id = segni[h]
        if id then
            local ok, si = n("MAP::SET_BLIP_COORDS", "i32,v3->b", id, x, y, z)
            segni_no[h] = if ok and si == false then (segni_no[h] or 0) + 1 else 0
            if segni_no[h] >= 20 and segni_rifatti < 6 then -- cinque secondi di no: il gioco l'ha tolto, se ne fa un altro. Uno solo puo' essere un altro script in corso
                segni_no[h] = 0
                segni[h] = nil
                pcall(GameUI.remove_blip, id)
                id = nil :: any
            end
        end
        if not id and segni_rifatti < 6 then
            local ok, nuovo, perche = pcall(GameUI.blip, { coords = { x, y, z }, text = K.T("ord_rinforzi"), color = 0x41DD2EAF } :: any) -- bianco
            if ok and type(nuovo) == "number" then
                segni[h] = nuovo
            end
            segni_rifatti += 1
            log("segno sulla mappa: " .. (if ok and nuovo then "messo" else "no: " .. tostring(if ok then perche else nuovo)))
        end
    end
end

---------------------------------------------------------------- togliere solo cio' che e' nostro

-- solo per gli agenti
local function togli(h: string)
    if not K.esiste(h) then
        return
    end
    n("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", h, false) -- se poi resta, non resta immortale
    n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
    local b = buffer.fromstring(h)
    n("PED::DELETE_PED", "buf->", b)
    if buffer.tostring(b) ~= VUOTO then
        n("ENTITY::_DELETE_ENTITY_DEFERRED", "h->", h)
    end
end

local function lascia(h: string)
    if not K.esiste(h) then
        return
    end
    n("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(h))
end

local function prenota(h: string?, tipo: string)
    if h then
        table.insert(da_togliere, { h = h, tipo = tipo, prove = 0, colpi = 0 })
    end
end

-- la volante su cui sei salito tu non si toglie mai piu', neanche se l'hai parcheggiata: si lascia al gioco
local usate: { [string]: boolean } = {} -- passa anche alla versione nuova dello script (vise.hot)
local ultimo_p: string? = nil
local function segna_usate(p: string?)
    if not p or not K.esiste(p) then
        return
    end
    ultimo_p = p
    local ok, v = n("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", p, false)
    local ok2, u = n("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
    for _, h in { if ok then v else VUOTO, if ok2 then u else VUOTO } do
        if type(h) == "string" and h ~= VUOTO and not usate[h] and K.esiste(h) and modello(h) == chiave(AUTO) then
            usate[h] = true
            log("sei salito su una volante: da adesso non la tolgo piu'")
        end
    end
end
local function giocatore_su(h: string): boolean
    if usate[h] then
        return true
    end
    local p = giro and giro.p or ultimo_p
    if not p or not K.esiste(p) then
        return false
    end
    local ok, v = n("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", p, false)
    if ok and v == h then
        return true
    end
    local ok2, si = n("PED::IS_PED_IN_VEHICLE", "h,h,b,b,b->b", p, h, false, false, false) -- qualunque posto
    if ok2 then
        return si == true
    end
    return in_auto(p) -- non si sa quale: nel dubbio non si tocca
end

local function togli_passo()
    local restano, agenti = {}, 0
    for _, e in da_togliere do
        if e.tipo == "agente" and K.esiste(e.h) then
            agenti += 1
        end
    end
    for _, e in da_togliere do
        if K.esiste(e.h) then
            if e.tipo == "auto" and giocatore_su(e.h) then
                lascia(e.h)
                log("la volante l'hai usata tu: resta al gioco")
                continue
            end
            -- prima chi e' dentro, poi l'auto (il contrario puo' chiudere il gioco)
            if e.tipo ~= "auto" then
                togli(e.h)
            elseif e.colpi < COLPI and agenti == 0 and auto_vuota(e.h) then
                e.colpi += 1
                e.nostra = Veicoli.togli_auto(e.h)
            end
            e.prove += 1
            if e.prove < 40 and (e.colpi < COLPI or e.ultima == nil) then
                e.ultima = if e.colpi >= COLPI then true else nil -- un giro in piu' per vedere se l'ultima prova e' servita
                table.insert(restano, e)
            elseif e.tipo == "auto" then
                Veicoli.libera(e.h)
                log("la volante non se ne va dopo " .. e.colpi .. " prove (di questo script: " .. (if e.nostra then "si" else "no")
                    .. "): liberata, la toglie il gioco")
            else
                n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", e.h, false) -- torna del gioco
                n("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", e.h, false)
                n("PED::SET_PED_CAN_RAGDOLL", "h,b->", e.h, true)
                lascia(e.h)
                log("non riesco a togliere " .. e.tipo .. ": resta al gioco")
            end
        elseif e.tipo == "auto" and e.colpi > 0 then
            log("volante tolta, prove " .. e.colpi .. ", di questo script: " .. (if e.nostra then "si" else "no"))
        end
    end
    da_togliere = restano
end

-- scioglie la pattuglia: tutto quello che e' nostro va in lista per essere tolto
local function sciogli(perche: string)
    local s = sq
    sq = nil
    if not s then
        return
    end
    togli_segni()
    if cast then
        pcall(function()
            for _, a in s.agenti do
                cast:untrack(a.h)
            end
            cast:cleanup("delete")
        end)
    end
    if s.chiesto then
        Veicoli.persa(s.chiesto)
    end
    for _, a in s.agenti do
        prenota(a.h, "agente")
    end
    prenota(s.auto, "auto")
    if s.auto or #s.agenti > 0 then
        log("pattuglia tolta: " .. perche)
    end
end

---------------------------------------------------------------- pattuglia nostra (B)

local function fase(s: any, f: string)
    s.fase, s.t, s.ritmo = f, 0, 0
    log("fase " .. f)
end

-- non e' riuscita: la chiamata non si conta
local function fallita(perche: string)
    log("non riuscita: " .. perche)
    local finita = sq and sq.finita
    sciogli(perche)
    if finita then
        return
    end
    turno.n = math.max(0, turno.n - 1)
    stato = "rin_fallita"
    K.avviso("rin_fallita_avviso")
end

local function vivi(s: any): number
    local k = 0
    for _, a in s.agenti do
        if not a.caduto then
            k += 1
        end
    end
    return k
end


-- ogni mezzo secondo per ogni agente a terra: il criminale vivo piu' vicino, mai il giocatore
-- Jason scavalca una recinzione e loro restano fuori (utente, 27/12): si ricordano i suoi ultimi passi, e chi resta bloccato riparte da uno di
-- quelli, alle sue spalle. Mai davanti ai suoi occhi, ne' da dove sparisce ne' dove compare
local PASSO, PASSI, BLOCCATO, PERSO = 1.5, 40, 5, 12 -- metri tra due passi; quanti; secondi fermo lontano da lui; secondi a piu' di 40 metri
local LASCIATI = 60 -- metri: scesi piu' lontano, non arrivano piu' a piedi
local DIETRO, ANCORA = 7, 18 -- metri da Jason: piu' vicino lo si vede dalla telecamera
local function traccia(s: any)
    local g = giro
    local t = s.tracce or {}
    s.tracce = t
    local prima = s.dov_era
    s.dov_era = { x = g.x, y = g.y, z = g.z }
    -- solo dove sta coi piedi per terra: due letture di fila quasi alla stessa altezza, e non di corsa in auto
    if not prima or math.abs(prima.z - g.z) > 0.4 or dist(prima.x, prima.y, g.x, g.y) > 6 then
        return
    end
    local ok, su = n("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", g.p, false, false, false)
    if not ok or su == true then
        return
    end
    for _, come in { "PED::IS_PED_SWIMMING", "PED::IS_PED_CLIMBING" } do -- li' un agente non ci starebbe in piedi
        local okc, si = n(come, "h->b", g.p)
        if not okc or si == true then
            return
        end
    end
    local u = t[#t]
    if not u or dist(u.x, u.y, g.x, g.y) >= PASSO or math.abs(u.z - g.z) > 1 then
        table.insert(t, s.dov_era)
        if #t > PASSI then
            table.remove(t, 1)
        end
    end
end
local function riporta(s: any, a: any, x: number, y: number, dj: number, perche: string): boolean
    local g = giro
    if in_vista(g, x, y) or in_auto(a.h) then
        return false
    end
    for i = #(s.tracce or {}), 1, -1 do
        local q = s.tracce[i]
        local d = dist(q.x, q.y, g.x, g.y)
        local buono = d >= DIETRO and d <= ANCORA and d < dj - 3 and math.abs(q.z - g.z) <= 3 and not in_vista(g, q.x, q.y, 0.2)
        for _, altro in s.agenti do
            buono = buono and (altro == a or not K.esiste(altro.h) or lontano_da(altro.h, q.x, q.y) >= 1.5)
        end
        if buono then
            if not n("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", a.h, q.x, q.y, q.z, false, false, false, 0.0) then
                return false
            end
            n("TASK::CLEAR_PED_TASKS", "h,b->", a.h, true)
            log(string.format("agente %s a %.0f m da te: riportato alle tue spalle, a %.0f m", perche, dj, d))
            return true
        end
    end
    return false
end
local function proteggi(a: any, dt: number)
    a.sordo = (a.sordo or 0) + dt
    if a.sordo >= 3 then -- il gioco puo' rimetterlo com'era
        a.sordo = 0
        n("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", a.h, true)
        n("PED::SET_PED_CAN_RAGDOLL", "h,b->", a.h, false) -- un colpo, o una spinta di Jason, non li butta a terra
        n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", a.h, true)
    end
end
---------------------------------------------------------------- come si muovono e a chi sparano

-- Chiesto dall'utente il 29/12: stavano addosso a Jason e sparavano solo a chi avevano davanti. Adesso lo seguono piu' larghi, uno per lato, stanno
-- fermi quando lui e' fermo, si tolgono di mezzo, e sparano a chi vedono da qualunque parte sia
local LATO, INDIETRO = 3, -5.5 -- il posto di ognuno rispetto a Jason
local FERMI_ENTRO, RIPARTE = 9, 11 -- metri: lui fermo e loro entro tanto, restano dove sono; oltre, lo raggiungono
local PIANO = 2.5 -- metri di dislivello: oltre, e' un piano sopra o sotto, e "vicino" in pianta non vale
local TORNATO = 12 -- metri: chi era oltre LEGA ricomincia a sparare da qui
local CIECO = 28 -- metri: fin qui va bene anche un criminale che non vede
local INUTILE, SALTA = 8, 6 -- secondi contro uno mai visto senza sparare un colpo, e poi per quanto lo si lascia stare
local LETTURE = 2 -- visuale: letture per agente a giro (mezzo secondo)
local vista = { letture = 0, si = 0 } -- per il log

-- quanto si muove Jason: `vel` in m/s, `fermo_t` da quanti secondi resta entro 3 metri dallo stesso punto
local function passo_di_jason(s: any, dt: number)
    local g, q = giro, s.jason
    if not q then
        s.jason = { x = g.x, y = g.y, ax = g.x, ay = g.y, vel = 0, fermo_t = 0 }
        return
    end
    q.vel = dist(q.x, q.y, g.x, g.y) / dt
    q.x, q.y = g.x, g.y
    if dist(q.ax, q.ay, g.x, g.y) > 3 then
        q.ax, q.ay, q.fermo_t = g.x, g.y, 0
    else
        q.fermo_t += dt
    end
end

-- un agente vede questo criminale? nil = la funzione non risponde
local function vede(a: any, h: string): boolean?
    local ok, si = n("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY", "h,h,b,b->b", a.h, h, false, false)
    if not ok or type(si) ~= "boolean" then
        return nil
    end
    vista.letture += 1
    vista.si += if si then 1 else 0
    return si
end

-- i criminali in piedi, letti una volta sola per tutti e due gli agenti
local function in_piedi(gang: { string }, p: string): { any }
    local l = {}
    for _, h in gang do
        if h ~= p and K.esiste(h) and not K.giu(h) then
            local x, y = K.pos(h)
            if x then
                table.insert(l, { h = h, x = x, y = y, dj = dist(x, y, giro.x, giro.y) })
            end
        end
    end
    return l
end
-- il criminale a cui sparare, i metri, e se lo vede. Chi vede viene prima; se non vede nessuno va bene lo stesso il migliore li' vicino, e la linea di
-- tiro la cerca il combattimento del gioco (30/12, Southside 3: 53 si su 863 letture con la gang a 9-20 metri, e non sparavano mai)
local function scegli(a: any, p: string, gang: { any }, x: number, y: number, dt: number): (string?, number, boolean)
    local note = a.viste or {}
    a.viste = {}
    local l = {}
    for _, g in gang do
        local h, d = g.h, dist(g.x, g.y, x, y)
        if d < TIRO then
            local v = note[h] or { t = math.huge, visto_t = math.huge, salta = 0, inutile = 0 }
            v.t += dt
            v.visto_t += dt
            v.salta = math.max(0, v.salta - dt)
            v.dj = g.dj
            v.d, v.voto = d, g.dj + d * 0.3 - (if v.contro then 15 else 0) - (if h == a.bersaglio then 8 else 0)
            a.viste[h] = v
            table.insert(l, { h = h, v = v })
        end
    end
    for i = 1, LETTURE do
        -- prima si conferma il migliore tra quelli che vedeva, poi quello letto da piu' tempo (o mai: allora il piu' vicino)
        local chi: any = nil
        for _, e in l do
            if i == 1 and e.v.si and e.v.t > 1 and (not chi or e.v.voto < chi.v.voto) then
                chi = e
            end
        end
        if not chi then
            for _, e in l do
                if e.v.t > 1 and (not chi or e.v.t > chi.v.t or e.v.t == chi.v.t and e.v.voto < chi.v.voto) then
                    chi = e
                end
            end
        end
        if not chi then
            break
        end
        chi.v.si, chi.v.t, chi.v.contro = vede(a, chi.h), 0, combatte(chi.h, p)
        if chi.v.si then
            chi.v.visto_t = 0
        end
    end
    local meglio: any, meno, visto = nil, math.huge, false
    for _, e in l do
        local suo = e.h == a.bersaglio
        local si = e.v.visto_t <= (if suo then 3 else 1) -- chi ha gia' sotto tiro si puo' nascondere un momento
        if si or e.v.salta <= 0 and e.v.d <= CIECO and e.v.dj <= LEGA then -- piu' lontano da Jason non ci arriverebbero: avanti e indietro
            -- appena cominciato non si cambia, se non per uno che si vede
            local voto = e.v.voto - (if si then 1000 else 0) - (if suo and a.su < 3 then 500 else 0)
            if voto < meno then
                meglio, meno, visto = e, voto, si
            end
        end
    end
    return if meglio then meglio.h else nil, if meglio then meglio.v.d else math.huge, visto
end

-- troppo vicino a Jason, o tra lui e quello che guarda: un passo di lato e indietro, una volta, poi per qualche secondo basta
local libero = buffer.create(32)
local function posto_libero(s: any, a: any, x: number, y: number, avanti: boolean): (number?, number?, number?)
    local g = giro
    local dx, dy = sguardo(g)
    if not dx then
        return nil
    end
    local function altri_lontani(qx: number, qy: number): boolean
        for _, altro in s.agenti do
            if altro ~= a and K.esiste(altro.h) and lontano_da(altro.h, qx, qy) < 2 then
                return false
            end
        end
        return true
    end
    local mio = if (x - g.x) * -dy + (y - g.y) * dx >= 0 then 1 else -1 -- dalla parte dove sta gia': non attraversa davanti a lui
    local punti = {}
    if avanti and (x - g.x) * dx + (y - g.y) * dy > 0 then -- in una porta stretta alle spalle di Jason non ci passa: lo precede. Mai se dovrebbe attraversarlo
        punti = { { 6.5, 2.5 * mio }, { 6.5, -2.5 * mio }, { 6.5, 0 } }
    end
    -- a 5,7 metri: se Jason si gira e lo guarda, non e' di nuovo "davanti"
    table.insert(punti, { -4.5, 3.5 * mio })
    table.insert(punti, { -4.5, -3.5 * mio })
    for _, q in punti do
        local qx, qy = g.x + dx * q[1] - dy * q[2], g.y + dy * q[1] + dx * q[2]
        buffer.fill(libero, 0, 0)
        local ok, si = n("PATH::GET_SAFE_COORD_FOR_PED", "v3,b,buf,i32->b", qx, qy, g.z, false, libero, SICURO)
        if ok and si == true then
            local lx, ly, lz = buffer.readf32(libero, 0), buffer.readf32(libero, 4), buffer.readf32(libero, 8)
            if dist(lx, ly, qx, qy) <= (if q[1] > 0 then 1 else 2) and math.abs(lz - g.z) <= 2 and altri_lontani(lx, ly) then
                return lx, ly, lz
            end
        end
    end
    for i = #(s.tracce or {}), 1, -1 do -- dove Jason e' passato si cammina di sicuro
        local q = s.tracce[i]
        local d = dist(q.x, q.y, g.x, g.y)
        if d >= 4 and d <= 9 and math.abs(q.z - g.z) <= 1.5 and not in_vista(g, q.x, q.y) and altri_lontani(q.x, q.y) then
            return q.x, q.y, q.z - 1
        end
    end
    return nil
end
local function si_sposta(s: any, a: any, x: number, y: number, dj: number, dt: number): boolean
    -- Jason lo punta: lo sta mandando via. Nello scontro solo per i primi due secondi: poi e' lui che gli sta davanti alla mira, e lo sparo e' spento
    a.mirato_t = if s.mirato == a then (a.mirato_t or 0) + dt else 0
    if s.mirato == a and (a.mirato_t <= 2 or s.finita or not s.op.sparato) then
        a.impiccio = 0
        return false
    end
    local male = dj < 2 or s.mirato == a and dj < 12 and in_vista(giro, x, y, 0.87) -- anche da piu' lontano gli copre il bersaglio
    if not male and dj < 5 and not s.finita then -- a cose fatte li si guarda per mandarli via, e anche prima dello sparo: con LT stanno fermi
        male = (s.op.sparato or not (vise.input.is_down("RMB") or vise.input.pad_is_down("LT"))) and in_vista(giro, x, y, 0.87)
    end
    a.impiccio = if male then (a.impiccio or 0) + dt else 0
    if a.impiccio < 1 or a.riposo > 0 then
        return false
    end
    local avanti = a.ritenta > 0 and dist(x, y, a.da_x, a.da_y) < 1.5 -- quello di prima non e' servito: e' ancora li'
    local qx, qy, qz = posto_libero(s, a, x, y, avanti)
    a.riposo = if a.bersaglio then 8 else 4 -- anche senza un posto: non si cerca a ogni giro
    if not qx or not n("TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", a.h, qx, qy, qz, if a.bersaglio then 2.0 else 1.0, VUOTO, false, 0, -1.0) then
        return false
    end
    a.impiccio, a.via, a.via_x, a.via_y = 0, 4, qx, qy
    a.da_x, a.da_y, a.ritenta, a.sceso = x, y, if avanti then 0 else 15, nil
    a.bersaglio, a.segue = nil, nil
    a.conti.mosse += 1
    return true
end

-- per il log: ogni 20 secondi di assalto, una riga per agente
local function conti_nuovi(): any
    return { t = 0, attivo = 0, ciechi = 0, contro = 0, spari = 0, segue = 0, fermo = 0, metri = 0, mosse = 0, bersagli = 0 }
end
local function conta_passo(s: any, a: any, dj: number, dt: number, combatte_lui: boolean)
    if not s.op.sparato or s.finita then
        return
    end
    local c = a.conti
    c.t += dt
    c.metri += dj * dt
    if a.bersaglio then
        c.contro += dt
        c.attivo += if combatte_lui then dt else 0
    elseif a.fermo > 0 then
        c.fermo += dt
    else
        c.segue += dt
    end
    if c.t >= 20 then
        log(string.format("agente %d, %.0f s: contro criminali %.0f s, in combattimento %.0f s (%d bersagli nuovi, %d non visti, visto sparare %d volte), in cammino %.0f s, fermo %.0f s, in media a %.0f m da te, spostato di mezzo %d volte; visuale %d si su %d",
            a.posto + 2, c.t, c.contro, c.attivo, c.bersagli, c.ciechi, c.spari, c.segue, c.fermo, c.metri / c.t, c.mosse, vista.si, vista.letture))
        a.conti = conti_nuovi()
    end
end

-- a ogni tick, solo per chi ha un bersaglio: un colpo dura un fotogramma, ogni mezzo secondo non si vedeva
local function guarda_spari(s: any)
    for _, a in s.agenti do
        if a.bersaglio and not a.caduto and s.op.sparato and K.esiste(a.h) then
            local ok, si = n("PED::IS_PED_SHOOTING", "h->b", a.h)
            if ok and si == true then
                a.tiro_t = 0
                if not a.sparava then
                    a.conti.spari += 1
                end
            end
            a.sparava = ok and si == true
        end
    end
end
-- per il log: l'arma che ha in mano, col codice del gioco (0x5595784F = nessuna)
local arma_b = buffer.create(16)
local MANI_VUOTE = 0x5595784F
local function scrivi_arma(a: any, quando: string): boolean -- true = di sicuro a mani vuote
    buffer.fill(arma_b, 0, 0)
    local ok, si = n("WEAPON::GET_CURRENT_PED_WEAPON", "h,buf,i32,b->b", a.h, arma_b, 0, false)
    local oka, armato = n("WEAPON::IS_PED_ARMED", "h,i32->b", a.h, 6)
    log(string.format("agente %d, %s: arma in mano %s, armato %s", a.posto + 2, quando,
        if ok then string.format("0x%08X (%s)", buffer.readu32(arma_b, 0), tostring(si)) else "non letta", if oka then tostring(armato) else "non letto"))
    local w = buffer.readu32(arma_b, 0)
    return ok and oka and armato == false and (w == 0 or w == MANI_VUOTE)
end
-- a mani vuote quando comincia l'assalto: gli si mette in mano la migliore che ha; se non ne ha, prima gli si ridanno quelle di quando e' arrivato.
-- Una volta sola per agente
local function impugna(a: any)
    local ok, w = n("WEAPON::GET_BEST_PED_WEAPON", "h,b,b->u32", a.h, false, false)
    if ok and type(w) == "number" and w ~= 0 and w ~= MANI_VUOTE then
        a.disarmato = nil
        local fatto = n("WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32->", a.h, w, true, 0, false, false, 4)
        log(string.format("agente %d a mani vuote: gli metto in mano 0x%08X%s", a.posto + 2, w, if fatto then "" else ", rifiutato"))
        a.arma_t = 2
    elseif a.disarmato == 1 then
        a.disarmato = 2 -- al prossimo giro si riprova
        if K.annuncia then
            K.annuncia("rinforzi", "WEAPON::_GIVE_WEAPON_COLLECTION_TO_PED")
        end
        local dato = NpcDirector.give_loadout(a.h, NpcDirector.LOADOUTS.POLICE_OFFICER)
        log(string.format("agente %d senza armi: ridate %s", a.posto + 2, if dato then "si" else "no"))
    else
        a.disarmato = nil
        log(string.format("agente %d resta senza armi", a.posto + 2))
    end
end

local function agente_passo(s: any, a: any, p: string, gang: { any }, dt: number)
    if a.caduto then
        return
    end
    if not K.esiste(a.h) or K.morto(a.h) then
        a.caduto = true
        log("un agente nostro e' caduto")
        return
    end
    proteggi(a, dt)
    a.ordine += dt
    a.su, a.tiro_t = (a.su or 0) + dt, (a.tiro_t or 0) + dt
    a.riposo, a.ritenta = math.max(0, (a.riposo or 0) - dt), math.max(0, (a.ritenta or 0) - dt)
    a.conti = a.conti or conti_nuovi()
    if combatte(a.h, p) then
        n("TASK::CLEAR_PED_TASKS", "h,b->", a.h, true)
        a.bersaglio, a.ordine, a.segue, a.via = nil, 99, nil, nil
        if not a.contro then
            a.contro = true
            log("un agente nostro ce l'aveva con te: fermato")
        end
    else
        a.contro = false
    end
    for _, g in K.a_terra() do -- vivo ma fuori combattimento: non gli si spara
        if combatte(a.h, g) then
            n("TASK::CLEAR_PED_TASKS", "h,b->", a.h, true)
            a.bersaglio, a.ordine, a.segue, a.via = nil, 99, nil, nil
            break
        end
    end
    local x, y, z = K.pos(a.h)
    if not x then
        return
    end
    a.fermo = if a.x and dist(x, y, a.x, a.y) < 0.4 then a.fermo + dt else 0
    a.x, a.y = x, y
    -- si muovono con Jason (chiesto dall'utente il 27/12: prima andavano al covo per conto loro). Sparano solo ad assalto cominciato, a chi
    -- vedono, restandogli vicino; oltre LEGA smettono e lo raggiungono
    local dj = lontano_da(p, x, y)
    local okv, guida = n("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false)
    local a_piedi_lui = okv and guida ~= true
    if dj > LEGA then
        a.rientra = true
    elseif dj <= TORNATO then
        a.rientra = false
    end
    -- bloccato = vuole raggiungerlo e non si muove. Chi combatte sta bene dov'e'
    local spara = a.bersaglio ~= nil and dj <= LEGA and K.esiste(a.bersaglio) and combatte(a.h, a.bersaglio)
    conta_passo(s, a, dj, dt, spara)
    if s.op.sparato and not a.arma_detta then
        a.arma_detta = true
        a.disarmato = if scrivi_arma(a, "assalto cominciato") then 1 else nil
    elseif a.disarmato then
        impugna(a)
    elseif a.arma_t then
        a.arma_t -= dt
        if a.arma_t <= 0 then
            a.arma_t = nil
            scrivi_arma(a, "dopo")
        end
    elseif spara and a.su >= 2 and not a.arma_detta2 then
        a.arma_detta2 = true
        scrivi_arma(a, "in combattimento")
    end
    a.bloccato = if dj <= RIPARTE or spara then 0 elseif a.fermo > 0 then (a.bloccato or 0) + dt else math.max(0, (a.bloccato or 0) - dt)
    local dislivello = math.abs(z - giro.z) -- caduto sotto o in un buco: in piano sembra accanto a Jason, e non puo' piu' morire
    a.perso = if dj <= 40 and dislivello <= 12 then 0 else (a.perso or 0) + dt
    if not a_piedi_lui then -- stanno fermi apposta
        a.bloccato, a.perso = 0, 0
        if a.via then
            a.via, a.impiccio, a.ordine = nil, 0, 99
            n("TASK::CLEAR_PED_TASKS", "h,b->", a.h, true)
        end
    end
    if a.arrivato == nil or dj <= LASCIATI then -- la volante li ha lasciati lontano: subito da lui, appena si puo'
        a.arrivato = dj <= LASCIATI
    end
    if a_piedi_lui and (not a.arrivato or a.bloccato >= BLOCCATO or a.perso >= PERSO)
        and riporta(s, a, x, y, if dislivello > 12 then math.max(dj, 40) else dj, if a.arrivato then "bloccato" else "sceso lontano,") then
        a.bloccato, a.perso, a.fermo, a.x = 0, 0, 0, nil
        a.bersaglio, a.segue, a.ordine, a.via = nil, nil, 99, nil
        return
    end
    if a.via then -- si sta togliendo di mezzo
        a.via -= dt
        local su = in_auto(a.h)
        if su and not a.sceso then -- quell'ordine vale "con qualunque mezzo"
            a.sceso, a.via = true, 4
            log("un agente e' salito su un veicolo per spostarsi: lo faccio scendere")
            n("TASK::TASK_LEAVE_ANY_VEHICLE", "h,i32,i32->", a.h, 0, 0)
        end
        if a.via > 0 and (su or a.sceso) then -- scende, poi torna alle regole di sempre
            if su then
                return
            end
        elseif a.via > 0 and dj <= LEGA and dist(x, y, a.via_x, a.via_y) > 1.2 then
            return
        end
        a.via, a.ordine = nil, 99
    end
    if a_piedi_lui and dislivello <= PIANO and si_sposta(s, a, x, y, dj, dt) then
        return
    end
    local v = a.bersaglio and a.viste and a.viste[a.bersaglio]
    if v then -- si contano anche se in mezzo e' tornato da Jason
        v.inutile = if v.visto_t <= 1 or a.tiro_t <= 1 then 0 else v.inutile + dt
        if v.inutile >= INUTILE then -- c'e' un muro: un altro, o qualche secondo con Jason
            v.salta, v.inutile = SALTA, 0
        end
    end
    local meglio: string?, d: number, visto: boolean = nil, math.huge, false
    if s.op.sparato and not (a_piedi_lui and dj > LEGA) then
        meglio, d, visto = scegli(a, p, gang, x, y, dt)
    end
    if meglio and a_piedi_lui and a.rientra and a.fermo < 3 then -- chi gli va dietro ma e' bloccato (un muro, una recinzione) spara da dov'e'
        meglio = nil
    end
    if meglio then
        if meglio == a.bersaglio and (a.ordine < 3 or spara and (a.ordine < 15 or a.tiro_t < 15)) then -- l'ordine si ripete solo se non combatte piu', o non spara mai: ripeterlo lo interrompe
            return
        end
        if meglio ~= a.bersaglio then
            a.su = 0
            a.conti.bersagli += 1
            a.conti.ciechi += if visto then 0 else 1
            if not a.primo then
                a.primo = true
                log(string.format("agente nostro contro un criminale a %.0f m, a %.0f m da te, %s", d, dj, if visto then "lo vede" else "non lo vede"))
            end
        end
        a.bersaglio, a.ordine, a.segue = meglio, 0, nil
        n("TASK::TASK_COMBAT_PED", "h,h,u32,i32,i32,i32->", a.h, meglio, 0, 16, 0, 0) -- 0 = come HotCoffee e npc_director; con 6000 sembra durare sei secondi
        return
    end
    if a.bersaglio then
        a.bersaglio, a.segue = nil, nil
        n("TASK::CLEAR_PED_TASKS", "h,b->", a.h, true)
    end
    local lui_fermo = s.jason.fermo_t >= 3
    if not a_piedi_lui or lui_fermo and dj <= FERMI_ENTRO and dislivello <= PIANO then -- Jason in auto: non gli si corre dietro. Fermo: restano dove sono
        if a.segue then
            a.segue = nil
            n("TASK::CLEAR_PED_TASKS", "h,b->", a.h, true)
        end
        return
    end
    if not a.segue and dislivello <= PIANO and dj <= (if lui_fermo then RIPARTE else 6) then -- gia' abbastanza vicino
        return
    end
    -- di corsa solo se lui corre o se sono indietro; al passo quando l'hanno ripreso
    local corre = if a.corre then dj > 8 or s.jason.vel > 2 else dj > TORNATO or s.jason.vel > 3
    -- si ripete se cambia passo, se e' fermo lontano, o se il gioco gli ha tolto l'ordine e se ne va per conto suo; e se Jason ha cambiato corpo
    if a.segue ~= p or corre ~= a.corre and a.ordine >= 2 or (dj > RIPARTE and a.fermo >= 3 and a.ordine >= 3) or (dj > LEGA and a.ordine >= 5) then
        if not a.segue and not a.detto then
            a.detto = true
            log(string.format("agente con te, da %.0f m", dj))
        end
        a.segue, a.ordine, a.fermo, a.corre = p, 0, 0, corre
        n("TASK::TASK_FOLLOW_TO_OFFSET_OF_ENTITY", "h,h,v3,f32,i32,f32,b,b,b,b,b->", a.h, p, if a.posto == -1 then -LATO else LATO, INDIETRO, 0,
            if corre then 3.0 else 1.0, -1, 2.0, true, false, false, false, false)
    end
end

local function chiedi_agente(s: any)
    local lato = (s.nodo.h or 0) + (if #s.agenti == 0 then 0 else math.pi)
    local q = { chi = "rinforzi", nome = "agente " .. #s.agenti + 1, modello = agente(), escluse = escluse, tipo = "persona", x = s.nodo.x + math.cos(lato) * (s.nodo.passo or 3), y = s.nodo.y + math.sin(lato) * (s.nodo.passo or 3), z = s.nodo.z + 0.3 }
    for _, h in agenti_li(q, 6) do
        escluse[h] = true -- un agente del gioco era gia' li': non si deve scambiare per il nostro
    end
    s.chiesto = Veicoli.chiesta(q)
    local chiesto = s.chiesto
    if K.annuncia then
        K.annuncia("rinforzi", "VISE::_CREATE_PED")
    end
    if cast == nil then
        cast = NpcDirector.Director.new({ auto_cleanup_on_unload = false })
    end
    cast:spawn_async({ model = q.modello, x = q.x, y = q.y, z = q.z, heading = s.nodo.h, mission_entity = true,
        search_radius = 3, timeout_ms = 8000, loadout = NpcDirector.LOADOUTS.POLICE_OFFICER, behavior = "none",
        async_candidates = function(x: number, y: number, z: number, raggio: number): { string } -- senza, il modulo userebbe GET_CLOSEST_PED
            return agenti_li({ tipo = "persona", modello = q.modello, x = x, y = y, z = z }, raggio)
        end },
        function(h: string?, err: string?)
            if sq ~= s then
                return
            end
            if h and K.esiste(h) then
                Veicoli.arrivata(chiesto)
                s.chiesto = nil
                if not provata and #s.agenti == 0 then
                    local okc, cop = n("PED::_IS_PED_A_COP", "h->b", h)
                    local nome = SQUADRE[quale]
                    if cop ~= true and altra_squadra(if okc then "per il gioco non e' un poliziotto" else "non si sa se e' un poliziotto") then
                        scartate[nome] = okc or nil
                        if not okc then
                            quale = #SQUADRE -- la domanda non funziona: l'agente di sempre
                        end
                        escluse[h] = true
                        pcall(cast.untrack, cast, h)
                        prenota(h, "agente")
                        s.t = 0
                        return -- il prossimo giro chiede un altro
                    end
                    provata = true
                    log(SQUADRE[quale] .. ": poliziotto per il gioco: " .. (if okc then tostring(cop) else "non letto"))
                end
                table.insert(s.agenti, { h = h, posto = #s.agenti - 1, ordine = 99, fermo = 0 })
                n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, true)
                n("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", h, true) -- contro trenta criminali morivano subito: non si possono uccidere (utente, 27/12)
                n("PED::SET_PED_CAN_RAGDOLL", "h,b->", h, false)
                n("PED::SET_PED_CONFIG_FLAG", "h,i32,b->", h, 50, true) -- la legge attacca solo i ricercati
                n("PED::SET_PED_CONFIG_FLAG", "h,i32,b->", h, 33, false) -- non puo' attaccare gli amici
            else
                log("agente non arrivato: " .. tostring(err))
                if not provata and #s.agenti == 0 and altra_squadra("non creato") then
                    Veicoli.persa(chiesto)
                    s.chiesto, s.t = nil, 0
                    return
                end
                s.agente_no = true
            end
        end)
end

local FASI: { [string]: (any, any, number) -> () } = {}

-- con l'auto non si puo': gli agenti arrivano di corsa. L'auto, se c'e' o se arriva tardi, si toglie
local function a_piedi(s: any, perche: string, scaduta: boolean?)
    if s.finita then
        fallita(perche)
        return
    end
    log("niente auto, vengono a piedi: " .. perche)
    if s.chiesto then
        Veicoli.persa(s.chiesto, scaduta)
        if s.chiesto.tipo == "persona" and cast then
            pcall(cast.cleanup, cast, "delete")
        end
    end
    prenota(s.auto, "auto")
    s.auto, s.chiesto, s.agente_no, s.nodo, s.k = nil, nil, nil, nil, 0
    fase(s, "apiedi")
end

-- la zona attorno al punto resta caricata finche' la pattuglia non parte
local function terra(s: any)
    n("STREAMING::REQUEST_COLLISION_AT_COORD", "v3->", s.nodo.x, s.nodo.y, s.nodo.z)
end

-- gli agenti sono a terra: possono combattere
local function pronti(s: any)
    for _, a in s.agenti do
        if K.esiste(a.h) then
            -- restano sordi a quello che vedono: accanto a Jason, con l'arma in mano, lo minacciavano e volevano arrestarlo (foto dell'utente,
            -- 27/12). Seguono e sparano solo per ordine nostro
            n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", a.h, true)
            n("PED::SET_PED_COMBAT_ATTRIBUTES", "h,i32,b->", a.h, 7, true)
            local ok, modo = n("PED::GET_PED_COMBAT_MOVEMENT", "h->i32", a.h) -- resta quello del gioco (2): con 1 non sparavano quasi mai (30/12)
            log("modo di combattere: " .. (if ok then tostring(modo) else "non letto"))
        end
    end
    fase(s, "assalto")
end

-- La funzione del gioco cerca una strada solo entro 25 m dal punto dato, e l'altezza conta: si prova quindi a cerchi
-- attorno al giocatore, a tre altezze (sua, del covo, dell'ultima strada trovata). Va bene un punto a 60-140 m da lui (piu'
-- lontano le auto restano ferme o cadono nel vuoto) e a 30-220 dal covo: vince il piu' vicino al covo fuori vista.
local RAGGI = { 70, 90, 110, 130 }
local GIRI = #RAGGI * 16 * 3
-- Prima dello sparo (s.quieta) l'auto arriva dalla parte di Jason e non si avvicina al covo: se la gang la vedesse, l'assalto comincerebbe senza di
-- lui. Allora vince il punto piu' vicino a lui, ad almeno COPERTO metri dal covo.
local COPERTO = 70
function FASI.strada(s: any, g: any, _dt: number)
    local c = s.op.covo
    if not modello_pronto() then
        if s.t > 10 then
            a_piedi(s, "modello dell'auto non pronto")
        end
        return
    end
    if Veicoli.sospesa("rinforzi", "volante") then -- mai due: la prima puo' essere ancora in strada
        a_piedi(s, "la volante di prima non si e' ancora ritrovata")
        return
    elseif not Veicoli.affidabile() then -- compare a 60 m o piu': non si ritroverebbe
        a_piedi(s, "da lontano un'auto non si ritrova")
        return
    end
    if not s.meta then
        s.verso = if s.quieta then { x = g.x, y = g.y, z = g.z } else c
        local v = s.verso
        local m = strada(v.x, v.y, v.z)
        s.meta = if m and dist(m.x, m.y, v.x, v.y) < 80 then m else { x = v.x, y = v.y, z = v.z }
        s.i = 0
        s.no = { nodo = 0, vicino = 0, lontano = 0, vista = 0, buoni = 0 }
        s.md = dist(s.meta.x, s.meta.y, v.x, v.y)
        s.senza_meta = s.meta ~= m
        return
    end
    for _ = 1, 4 do
        if s.i >= GIRI then
            break
        end
        local r = RAGGI[(s.i // 16) % #RAGGI + 1]
        local ang = (s.i % 16) * math.pi / 8
        local z = ({ g.z, c.z, s.zz or (g.z + c.z) / 2 })[s.i // (#RAGGI * 16) + 1]
        s.i += 1
        local q = strada(g.x + math.cos(ang) * r, g.y + math.sin(ang) * r, z)
        if not q then
            s.no.nodo += 1
            continue
        end
        s.zz = q.z
        local dc, dp = dist(q.x, q.y, c.x, c.y), dist(q.x, q.y, g.x, g.y)
        local dv = if s.quieta then dp else dc
        if (s.senza_meta or dv < s.md) and dv < 150 and not (s.quieta and dc < COPERTO) then -- la strada piu' vicina al covo, o a lui: li' scendono
            s.meta, s.md, s.senza_meta = q, dv, false
        end
        if dp < 60 or dc < (if s.quieta then COPERTO else 30) then
            s.no.vicino += 1
        elseif dp > 140 or dc > (if s.quieta then 320 else 220) then
            s.no.lontano += 1
        else
            if in_vista(g, q.x, q.y) then
                s.no.vista += 1
                if not s.riserva or dv < s.riserva.dv then
                    q.dv = dv
                    s.riserva = q
                end
            else
                s.no.buoni += 1
                if not s.scelto or dv < s.scelto.dv then
                    q.dv = dv
                    s.scelto = q
                end
            end
        end
    end
    if s.i < GIRI then
        return
    end
    log(string.format("strade: %d buone, %d in vista, %d troppo vicine, %d troppo lontane, %d punti senza strada",
        s.no.buoni, s.no.vista, s.no.vicino, s.no.lontano, s.no.nodo))
    local scelto = s.scelto or s.riserva
    if not scelto then
        fase(s, "apiedi")
        return
    end
    s.nodo = scelto
    log(string.format("punto sulla strada a %.0f m dal covo e %.0f da te, %s", dist(scelto.x, scelto.y, c.x, c.y),
        dist(scelto.x, scelto.y, g.x, g.y), if scelto == s.riserva then "in vista" else "fuori vista"))
    fase(s, "crea")
end

-- nessuna strada: i due agenti arrivano di corsa da un punto a piedi fuori vista (terreno sicuro trovato dal gioco)
local salvo = buffer.create(32)
function FASI.apiedi(s: any, g: any, dt: number)
    if s.nodo then
        terra(s)
        if s.chiesto then
            pcall(cast.tick, cast, dt)
            if s.agente_no then
                Veicoli.persa(s.chiesto)
                s.chiesto = nil
            end
        end
        if s.chiesto and s.t < 25 then
            return
        elseif not s.chiesto and not s.agente_no and #s.agenti < 2 then
            chiedi_agente(s)
        elseif #s.agenti == 0 then
            fallita("nessun agente a piedi")
        else
            if s.chiesto then -- il secondo non arriva: se compare tardi viene tolto
                Veicoli.persa(s.chiesto)
                s.chiesto = nil
                for _, a in s.agenti do
                    cast:untrack(a.h)
                end
                pcall(cast.cleanup, cast, "delete")
            end
            pronti(s)
        end
        return
    end
    -- dal lato del covo verso quello opposto, a 50 e 65 m; se gli agenti si vedono solo tra i vicini, a 42 e 47
    if (s.k or 0) >= 32 then
        fallita("nessuna strada e nessun punto a piedi")
        return
    end
    local c = s.op.covo
    local k = s.k or 0
    s.k = k + 1
    local lato = (if k % 2 == 0 then 1 else -1) * ((k % 16 + 1) // 2) * math.pi / 8
    local ang, r = math.atan2(c.y - g.y, c.x - g.x) + lato + (if s.quieta then math.pi else 0), if Veicoli.affidabile() then (if k < 16 then 50 else 65) else (if k < 16 then 42 else 47)
    buffer.fill(salvo, 0, 0)
    -- prima un marciapiede, poi un terreno qualunque: in campagna di marciapiedi non ce ne sono
    local ok, si = false, false
    local dove = ""
    for _, marciapiede in { true, false } do
        ok, si = n("PATH::GET_SAFE_COORD_FOR_PED", "v3,b,buf,i32->b", g.x + math.cos(ang) * r, g.y + math.sin(ang) * r,
            g.z, marciapiede, salvo, SICURO)
        if ok and si == true then
            dove = if marciapiede then "marciapiede" else "terreno"
            break
        end
    end
    if not ok or si ~= true then
        return
    end
    local x, y, z = buffer.readf32(salvo, 0), buffer.readf32(salvo, 4), buffer.readf32(salvo, 8)
    if x ~= x or y ~= y or z ~= z or dist(x, y, g.x, g.y) < 35 or s.quieta and dist(x, y, c.x, c.y) < COPERTO or dist(x, y, g.x, g.y) > (if Veicoli.affidabile() then 100 else 50) or in_vista(g, x, y) then
        return
    end
    s.nodo = { x = x, y = y, z = z, h = ang, passo = 1 }
    s.t = 0
    log(string.format("a piedi da %.0f m da te (%s)", dist(x, y, g.x, g.y), dove))
end


function FASI.crea(s: any, g: any, _dt: number)
    terra(s)
    local q = s.nodo
    if modello_pronto() then
        local l, riprova = Veicoli.lista({ tipo = "auto", modello = AUTO, x = q.x, y = q.y, z = q.z }, 8, g.p)
        if l then
            for _, c in l do -- quelle che c'erano prima non sono la nostra
                escluse[c.h] = true
            end
            if #l == 0 then -- se no c'e' una volante del gioco proprio li': si aspetta che passi
                local ok, r = n("VISE::_CREATE_VEHICLE", "u64,v3,f32->i32", AUTO, q.x, q.y, q.z + 0.5, q.h)
                if ok and r == 1 then
                    s.chiesto = Veicoli.chiesta({ chi = "rinforzi", tipo = "auto", nome = "volante", modello = AUTO, x = q.x, y = q.y, z = q.z, escluse = escluse })
                    s.chiesto.vuota = auto_vuota
                    fase(s, "auto")
                    return
                elseif not ok or r ~= 0 then
                    a_piedi(s, "auto rifiutata: " .. tostring(r))
                    return
                end
            end
        elseif not riprova then
            a_piedi(s, "l'auto non si ritroverebbe")
            return
        end
    end
    if s.t > 10 then
        a_piedi(s, "posto occupato o gioco impegnato")
    end
end

function FASI.auto(s: any, g: any, dt: number)
    terra(s)
    if s.auto then
        if not K.esiste(s.auto) then
            a_piedi(s, "auto sparita")
        elseif s.t > 0.7 then
            fase(s, "agenti")
        end
        return
    end
    s.ritmo -= dt
    if s.ritmo > 0 then
        return
    end
    s.ritmo = 0.3
    local h = Veicoli.cerca(s.chiesto, 8, g.p)
    if h then
        s.auto, s.chiesto, s.t = h, nil, 0
        n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
        n("VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH", "h,u32->", h, AUTO_VESTE)
    elseif s.t > 12 then
        a_piedi(s, "l'auto creata non si vede", true)
    end
end

-- un agente alla volta: il secondo si chiede quando il primo e' seduto
function FASI.agenti(s: any, _g: any, dt: number)
    terra(s)
    if not K.esiste(s.auto) then
        fallita("auto sparita")
        return
    end
    if s.chiesto then
        pcall(cast.tick, cast, dt)
        if s.agente_no then
            Veicoli.persa(s.chiesto)
            s.chiesto = nil
        end
    end
    s.ritmo -= dt
    if s.ritmo > 0 then
        return
    end
    s.ritmo = 0.4
    local ultimo = s.agenti[#s.agenti]
    if ultimo and not K.esiste(ultimo.h) then
        fallita("agente sparito")
        return
    end
    if ultimo and not in_auto(ultimo.h) then
        n("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", ultimo.h, s.auto, ultimo.posto)
        ultimo.sale = (ultimo.sale or 0) + 0.4
        if ultimo.sale > 5 then
            fallita("l'agente non sale in auto")
        end
        return
    end
    if #s.agenti == 2 or (#s.agenti == 1 and s.agente_no) then
        fase(s, "guida")
    elseif s.agente_no or s.t > 25 then
        if #s.agenti == 1 and not s.chiesto then
            fase(s, "guida")
        elseif #s.agenti == 0 then
            a_piedi(s, "nessun agente accanto all'auto")
        else
            fallita("nessun agente")
        end
    elseif not s.chiesto then
        chiedi_agente(s)
    end
end

function FASI.guida(s: any, g: any, dt: number)
    s.ritmo -= dt
    s.conta = (s.conta or 0) + dt
    if s.conta < 0.5 then
        return
    end
    local passati = s.conta
    s.conta = 0
    local x, y, z = nil, nil, nil
    if K.esiste(s.auto) then
        x, y, z = K.pos(s.auto)
    end
    local m = s.meta
    if not x or z < math.min(s.nodo.z, m.z) - 12 then
        fallita("auto persa")
        return
    end
    local d = dist(x, y, m.x, m.y)
    if s.quieta and dist(x, y, g.x, g.y) < 35 then -- va verso Jason, che puo' essere a piedi in mezzo alla strada: mai piu' vicino
        d = 0
    end
    s.resta = d
    s.fermo = if s.x and dist(x, y, s.x, s.y) < 0.5 then (s.fermo or 0) + passati else 0
    s.x, s.y = x, y
    n("STREAMING::REQUEST_COLLISION_AT_COORD", "v3->", x, y, z)
    local autista = s.agenti[1]
    -- il 30/12 ha girato 90 secondi e li ha lasciati a 293 m, a scontro finito
    if not s.meno or d < s.meno - 15 then
        s.meno, s.perde = d, 0
    else
        s.perde += passati
    end
    local tardi = if s.perde >= 14 then "non si avvicina"
        elseif s.op.sparato and s.t >= 12 and dist(x, y, g.x, g.y) > 80 then "assalto cominciato e sono lontani"
        elseif s.t > 45 then "tempo scaduto" else nil
    if d < 25 or s.fermo >= 12 or tardi or not K.esiste(autista.h) or K.morto(autista.h) then
        log(string.format("scendono a %.0f m dal covo (%s, %.0f s di strada)", dist(x, y, s.op.covo.x, s.op.covo.y),
            if d < 25 then "arrivati" elseif s.fermo >= 12 then "auto ferma" else tardi or "autista a terra", s.t))
        for _, a in s.agenti do
            if K.esiste(a.h) and not K.morto(a.h) then
                n("TASK::TASK_LEAVE_ANY_VEHICLE", "h,i32,i32->", a.h, 0, 0)
            end
        end
        fase(s, "scende")
        return
    end
    if s.ritmo <= 0 then
        s.ritmo = if s.t < 2 then 1.5 else 5 -- un ordine dato appena seduto a volte si perde
        n("TASK::TASK_VEHICLE_DRIVE_TO_COORD", "h,h,v3,f32,i32,u64,i32,f32,f32->", autista.h, s.auto, m.x, m.y, m.z,
            20.0, 1, 0, STILE_GUIDA, 6.0, 12.0)
    end
end

function FASI.scende(s: any, _g: any, dt: number)
    s.ritmo -= dt
    if s.ritmo > 0 then
        return
    end
    s.ritmo = 0.5
    local dentro = 0
    for _, a in s.agenti do
        if K.esiste(a.h) and not K.morto(a.h) and in_auto(a.h) then
            dentro += 1
            if s.t > 4 then
                n("PED::_WARP_PED_OUT_OF_VEHICLE", "h->", a.h)
            end
        end
    end
    if dentro > 0 and s.t < 8 then
        return
    end
    pronti(s)
end

-- oltre alla gang dell'elenco: chi combatte contro Jason li' vicino (K.estraneo: una persona, non un poliziotto e non dei nostri). Non conta per il covo
-- Solo se e' armato o spara: uno preso a pugni per strada non va colpito
local function minaccia(s: any, h: string): boolean
    s.armati = s.armati or {}
    if not s.armati[h] then
        local _, armato = n("WEAPON::IS_PED_ARMED", "h,i32->b", h, 6)
        local _, spara = false, false
        if armato ~= true then
            _, spara = n("PED::IS_PED_SHOOTING", "h->b", h)
        end
        s.armati[h] = armato == true or spara == true or nil
    end
    return s.armati[h] == true
end
local function altri_nemici(s: any, g: any): { string }
    local l = {}
    -- a covo ripulito ancora un minuto, finche' Jason e' li': qualcuno puo' sparargli ancora
    if not s.op.sparato or not K.estraneo or s.finita and ((s.finita_t or 0) > 60 or dist(g.x, g.y, s.op.covo.x, s.op.covo.y) > 120) then
        return l
    end
    local gia: { [string]: boolean } = { [g.p] = true }
    for _, h in s.gang do
        gia[h] = true
    end
    for _, h in K.vicini(g.p) do
        if not gia[h] and combatte(h, g.p) and lontano_da(h, g.x, g.y) <= TIRO and not K.morto(h) and K.estraneo(h) and minaccia(s, h) then
            table.insert(l, h)
        end
    end
    return l
end
-- la gang di s.gang e gli altri, senza doppioni; di quelli fuori elenco che contano per il covo, solo chi e' una minaccia
local function tutti_i_nemici(s: any): { string }
    local l, gia = {}, {}
    local strani = s.op.strani or {}
    for _, h in s.gang do
        if not strani[h] or K.esiste(h) and minaccia(s, h) then -- s.gang puo' essere vecchia di un secondo e mezzo
            gia[h] = true
            table.insert(l, h)
        end
    end
    for _, h in s.altri or {} do
        if not gia[h] then
            table.insert(l, h)
        end
    end
    return l
end

function FASI.assalto(s: any, g: any, dt: number)
    guarda_spari(s)
    s.ritmo -= dt
    if s.ritmo > 0 then
        return
    end
    s.ritmo = 0.5
    s.lista_t = (s.lista_t or 0) - 0.5
    if s.lista_t <= 0 or not s.gang then
        s.lista_t = 1.5
        s.gang, s.altri_ora = K.criminali(g.p, s.op.covo), true
    elseif s.altri_ora then -- mezzo secondo dopo: mai due letture dei vicini nello stesso giro
        s.altri_ora = nil
        s.altri = altri_nemici(s, g)
    end
    s.finita_t = if s.finita then (s.finita_t or 0) + 0.5 else 0
    passo_di_jason(s, 0.5)
    local gang = if s.op.sparato then in_piedi(tutti_i_nemici(s), g.p) else {}
    for _, a in s.agenti do
        agente_passo(s, a, g.p, gang, 0.5)
    end
end

---------------------------------------------------------------- mandarli via

-- Jason ne punta uno con LT (tasto destro) e preme freccia destra (H): tornano alla loro auto e se ne vanno (chiesto dall'utente il 27/12).
-- Finche' ne punta uno non puo' ne' sparargli ne' picchiarlo: comandi spenti a ogni tick, come fa il telefono; tolta la mira tornano da soli
local FERMI = { "INPUT_ATTACK", "INPUT_ATTACK2", "INPUT_MELEE_ATTACK", "INPUT_MELEE_ATTACK_LIGHT", "INPUT_MELEE_ATTACK_HEAVY",
    "INPUT_MELEE_ATTACK_COMBO", "INPUT_MELEE_GRAPPLE", "INPUT_MELEE_GRAPPLE_ATTACK" }
local fermi: { number }? = nil
local mirato = buffer.create(32)
local AVANTI, ATTESA_AUTO, RINUNCIA = 80, 25, 60 -- metri a cui l'auto, se non la guardi, sparisce; secondi per salire da soli; secondi, poi se ne vanno a piedi

-- chi sta puntando, per il gioco. Con LT e senza mirare davvero il gioco "da' attenzione" a qualcuno e lo dice con le ultime due (nel log di HotCoffee
-- del 28/12: "focusing=true via=interaction target"); con l'arma puntata, con la prima
-- (quella si guarda per prima: se dice un criminale, non si va oltre)
local PUNTATI = { { "PLAYER::GET_PLAYER_TARGET_ENTITY", "i32,buf->b", false }, { "PLAYER::GET_PLAYER_INTERACTION_TARGET_ENTITY", "i32,buf,b,b->b", true },
    { "PLAYER::_GET_PLAYER_CURRENT_FOCUS_ENTITY", "i32,buf->b", false } } :: { any }
local come_visto = "" -- per il log
local function puntato(s: any, g: any): (any, boolean) -- l'agente, e se il gioco dice che e' proprio lui
    if not (vise.input.is_down("RMB") or vise.input.pad_is_down("LT")) then
        return nil, false
    end
    local altro = false -- sta puntando una persona viva che non e' dei nostri
    come_visto = "nessuno"
    for i, f in PUNTATI do
        buffer.fill(mirato, 0, 0)
        local ok, si = false, nil
        if f[3] then
            ok, si = n(f[1], f[2], 0, mirato, false, false)
        else
            ok, si = n(f[1], f[2], 0, mirato)
        end
        local lui = if ok and si == true then buffer.readstring(mirato, 0, 16) else VUOTO
        if lui ~= VUOTO and lui ~= g.p and K.esiste(lui) then
            for _, a in s.agenti do
                if a.h == lui and not a.caduto then
                    come_visto = f[1]
                    return a, true
                end
            end
            local okp, persona = n("ENTITY::IS_ENTITY_A_PED", "h->b", lui)
            if okp and persona == true and not K.morto(lui) then
                altro = true
                if i == 1 then
                    break
                end
            end
        end
    end
    for _, a in s.agenti do
        if not a.caduto and K.esiste(a.h) then
            local ok, si = n("PLAYER::IS_PLAYER_FREE_AIMING_AT_ENTITY", "i32,h->b", 0, a.h)
            if ok and si == true then
                come_visto = "mira"
                return a, true
            end
        end
    end
    if altro then
        come_visto = "un altro"
        return nil, false
    end
    -- il gioco puo' non dirlo: basta averne uno davanti. A operazione finita, piu' largo. Serve solo a mandarli via: lo sparo non si spegne
    if s.op.sparato and not s.finita then -- in pieno scontro solo se il gioco dice che e' proprio lui: richiamarli costa una chiamata
        return nil, false
    end
    local meglio, meno = nil, if s.finita then 15 else 8
    for _, a in s.agenti do
        if not a.caduto and K.esiste(a.h) then
            local x, y = K.pos(a.h)
            local d = if x then dist(x, y, g.x, g.y) else math.huge
            if d < meno and in_vista(g, x, y, if s.finita then 0.7 else 0.94) then
                meglio, meno = a, d
            end
        end
    end
    come_visto = if meglio then "davanti" else "nessuno"
    return meglio, false
end

local function congeda(s: any, perche: string?)
    log(perche or "mandati via da te")
    if not perche then
        K.avviso("rin_vanno")
    end
    local posto = -1
    for _, a in s.agenti do
        if not a.caduto and K.esiste(a.h) then
            a.posto, a.ordine, a.spasso = posto, 99, nil
            a.bersaglio, a.segue = nil, nil
            posto += 1
            n("TASK::CLEAR_PED_TASKS", "h,b->", a.h, true)
        end
    end
    fase(s, "congedo")
end

-- a ogni tick, con gli agenti a terra
local function punta(s: any, g: any, dt: number)
    s.mirato = nil
    if s.finita and not s.spiegato and s.fase == "assalto" and vivi(s) > 0 then
        s.fin_t = (s.fin_t or 0) + dt
        if s.fin_t >= 8 then -- dopo l'avviso del covo ripulito
            s.spiegato = true
            K.avviso("rin_congeda")
        end
    end
    if s.fase ~= "assalto" and s.fase ~= "congedo" or in_auto(g.p) then -- in auto LT frena
        return
    end
    local a, certo = puntato(s, g)
    local premuto = s.fase == "assalto" and (vise.input.pad_just_pressed("DPAD_RIGHT") or vise.input.just_pressed("H"))
    if premuto and (vise.input.is_down("RMB") or vise.input.pad_is_down("LT")) then -- per capire dal log quando non funziona
        s.premute = (s.premute or 0) + 1
        if s.premute <= 6 then
            log("congedo: tasto premuto, visto: " .. come_visto)
        end
    end
    if not a then
        return
    end
    if certo then
        s.mirato = a -- non lo si sposta mentre lo punta (si_sposta)
        if not fermi then
            local l = {}
            for _, nome in FERMI do
                table.insert(l, vise.joaat(nome))
            end
            fermi = l
        end
        for _, h in fermi :: { number } do
            n("0xF863094301664992", "i32,u32,b->", 0, h, true)
        end
    end
    if premuto then
        congeda(s)
    end
end

-- in auto e lontani: agenti e volante insieme tornano al traffico del gioco. La volante il gioco non la fa cancellare (log del 27/12): tolti solo
-- gli agenti resterebbe vuota in mezzo alla strada
local function al_traffico(s: any)
    togli_segni()
    sq, stato = nil, nil
    for _, a in s.agenti do
        if cast then
            pcall(cast.untrack, cast, a.h)
        end
        if K.esiste(a.h) then
            n("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", a.h, false)
            n("PED::SET_PED_CAN_RAGDOLL", "h,b->", a.h, true)
            n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", a.h, false)
            lascia(a.h)
        end
    end
    Veicoli.libera(s.auto)
    log("se ne sono andati: tornano al traffico del gioco")
end

-- tornano all'auto, salgono e partono; quando non li vedi piu' si tolgono. Se l'auto non c'e', o l'hai presa tu, se ne vanno a piedi
function FASI.congedo(s: any, g: any, dt: number)
    s.ritmo -= dt
    if s.ritmo > 0 then
        return
    end
    s.ritmo = 0.5
    local vicino, visto = math.huge, false
    local fuori, dentro = {}, {}
    for _, a in s.agenti do
        if not a.caduto and K.esiste(a.h) and not K.morto(a.h) then
            local x, y = K.pos(a.h)
            if x then
                vicino = math.min(vicino, dist(x, y, g.x, g.y))
                visto = visto or in_vista(g, x, y)
            else
                vicino = 0 -- non si sa dov'e': non si toglie niente
            end
            a.ordine += 0.5
            proteggi(a, 0.5)
            table.insert(if in_auto(a.h) then dentro else fuori, a)
        end
    end
    if #fuori + #dentro == 0 then
        sciogli("non c'e' piu' nessuno")
        stato = nil
        return
    end
    local auto = s.auto ~= nil and K.esiste(s.auto) and not giocatore_su(s.auto)
    if not s.a_piedi and (not auto or #fuori > 0 and s.t > RINUNCIA) then
        s.a_piedi = true
        log("se ne vanno a piedi: " .. (if auto then "all'auto non ci arrivano" else "l'auto non c'e' piu'"))
        for _, a in dentro do
            n("TASK::TASK_LEAVE_ANY_VEHICLE", "h,i32,i32->", a.h, 0, 0)
        end
    end
    if auto and not s.partiti then -- rimasta li': non sparisce davanti a te
        local ax, ay = K.pos(s.auto)
        if ax then
            vicino = math.min(vicino, dist(ax, ay, g.x, g.y))
            visto = visto or in_vista(g, ax, ay)
        end
    end
    if vicino > LONTANO or vicino > (if s.a_piedi then 40 else AVANTI) and not visto then
        if s.partiti and auto and #fuori == 0 then
            al_traffico(s)
        else
            sciogli("se ne sono andati")
            stato = nil
        end
        return
    end
    if s.a_piedi then
        for _, a in fuori do
            if not a.spasso then
                a.spasso = true
                n("TASK::TASK_WANDER_STANDARD", "h,f32,i32->", a.h, 10.0, 0)
            end
        end
        return
    end
    if #fuori > 0 then
        local ax, ay = K.pos(s.auto)
        for _, a in fuori do
            local x, y = K.pos(a.h)
            if s.t > ATTESA_AUTO and x and ax and not in_vista(g, x, y) and not in_vista(g, ax, ay) then
                n("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", a.h, s.auto, a.posto) -- una recinzione in mezzo: se non guardi, e' gia' seduto
            elseif a.ordine >= 10 then
                a.ordine = 0
                n("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", a.h, s.auto, 20000, a.posto, 2.0, 1)
            end
        end
        return
    end
    if not s.partiti then
        s.partiti = true
        log("in auto: se ne vanno")
        dentro[1].ordine = 99
    end
    if dentro[1].ordine >= 15 then -- l'ordine appena seduto a volte si perde
        dentro[1].ordine = if s.ripartiti then 0 else 12
        s.ripartiti = true
        n("TASK::TASK_VEHICLE_DRIVE_WANDER", "h,h,f32,u32,b->", dentro[1].h, s.auto, 14.0, STILE_GUIDA, false)
    end
end

local function poliziotto(h: string): boolean
    local ok, si = n("PED::_IS_PED_A_COP", "h->b", h)
    return ok and si == true
end

---------------------------------------------------------------- log: chi arriva dopo la chiamata

local function si_no(b: boolean): string
    return if b then "si" else "no"
end

local function guarda(p: string, op: any, dt: number)
    local o = occhio
    if not o then
        return
    end
    o.t += dt
    o.ritmo += dt
    if o.t > 90 or op ~= o.op then
        occhio = nil
        return
    end
    if o.ritmo < 1 then
        return
    end
    o.ritmo = 0
    local c = o.op.covo
    local lista = K.vicini(p)
    for _, a in (if sq then sq.agenti else {}) do
        if not table.find(lista, a.h) then
            table.insert(lista, a.h)
        end
    end
    local gang: { string }? = nil
    for _, h in lista do
        local v: any = o.noti[h]
        if v == nil then
            local nostro = e_nostro(h)
            v = if nostro or poliziotto(h) then { nostro = nostro, dice = "", i = 0 } else false
            if v then
                o.n += 1
                v.i = o.n
            end
            o.noti[h] = v
        end
        if v and K.esiste(h) then
            local dice = "a terra"
            if not K.morto(h) then
                gang = gang or K.criminali(p, c)
                local contro = false
                for i, g in gang :: { string } do
                    if i > 12 or contro then
                        break
                    end
                    contro = combatte(h, g)
                end
                dice = string.format("contro la gang %s, contro di te %s", si_no(contro), si_no(combatte(h, p)))
            end
            if dice ~= v.dice and o.righe < 60 then -- solo i cambi
                o.righe += 1
                v.dice = dice
                log(string.format("agente %d (%s) a %.0f m dal covo: %s", v.i, if v.nostro then "nostro" else "gioco",
                    lontano_da(h, c.x, c.y), dice))
            end
        end
    end
end

---------------------------------------------------------------- quello che usa assalto.luau

M.nostro = e_nostro

-- `k`: T, log, vicini, annuncia, criminali, pos, esiste, morto, giu, a_terra (assalto_fuori.luau), salva, avviso, D. Si chiama una volta, al caricamento.
function M.inizia(k: any)
    K = k
    -- vise.hot passa lo stato solo tra un ricaricamento e l'altro, col gioco sempre aperto: dice
    -- cosa era stato chiesto e non ancora arrivato (la vecchia versione non puo' piu' aspettarlo)
    local caldo: any = nil
    pcall(function()
        local hot = (vise :: any).hot
        caldo = hot.take()
        hot.keep(function()
            return { veicoli = Veicoli.da_passare(), usate = usate, guasti = Nativi.da_passare() }
        end)
    end)
    if type(caldo) == "table" then
        Nativi.riprendi(caldo.guasti)
    end
    if type(caldo) == "table" and caldo.veicoli then
        Veicoli.riprendi(caldo.veicoli)
    end
    if type(caldo) == "table" and type(caldo.usate) == "table" then
        usate = caldo.usate
    end
    Veicoli.serve.rinforzi = { mia = nostra, trovata = function(e: any): string? -- comparsa dopo che si era smesso di aspettarla
        log((if e.tipo == "auto" then "auto" else "agente") .. " arrivato troppo tardi: tolto")
        prenota(e.h, if e.tipo == "auto" then "auto" else "agente")
        return nil
    end }
    K.D.rinforzi_ricercato = nil -- lasciato dalle versioni che segnavano un criminale come ricercato
end

local function mostra(op: any): boolean
    return op ~= nil and giro ~= nil and giro.op == op and (op.fase == "pronti" or op.fase == "assalto") and giro.d < M.VICINO
end

-- una pattuglia nostra ancora in piedi (o in arrivo) per questa operazione
local function impegnata(op: any): boolean
    return sq ~= nil and sq.op == op and (sq.fase ~= "assalto" or vivi(sq) > 0)
end

-- per la pagina: nil = niente pulsante; altrimenti { pronto, stato, resta, attesa, metri }
function M.pagina(op: any): any
    if not mostra(op) then
        return nil
    end
    local n_fatte = if turno.op == op then turno.n else 0
    local resta = M.MASSIMO - n_fatte
    local occupata = impegnata(op)
    return { pronto = resta > 0 and pausa <= 0 and not occupata, stato = stato, resta = resta,
        attesa = math.ceil(pausa), occupata = occupata,
        metri = if sq and sq.fase == "guida" then sq.resta else nil }
end

function M.chiama(op: any)
    local v = M.pagina(op)
    if not v or not v.pronto or K.morto(giro.p) then
        return
    end
    if sq then
        sciogli("ne parte un'altra") -- caduta, o di un'operazione gia' finita: mai due insieme
    end
    if turno.op ~= op then
        turno = { op = op, n = 0 }
    end
    turno.n += 1
    pausa = M.PAUSA
    occhio = { op = op, t = 0, ritmo = 0, noti = {}, n = 0, righe = 0 }
    escluse = {} -- chi si cerca ancora ha il suo elenco
    local gia = 0
    for _, h in K.vicini(giro.p) do
        if poliziotto(h) then
            escluse[h] = true
            occhio.noti[h] = false -- c'era gia'
            gia += 1
        end
    end
    log(string.format("chiamata %d di %d, fase %s, a %.0f m dal covo, agenti gia' vicini: %d",
        turno.n, M.MASSIMO, op.fase, giro.d, gia))
    prima_squadra()
    segni_rifatti = 0
    sq = { op = op, quieta = not op.sparato, fase = "strada", t = 0, ritmo = 0, agenti = {} }
    stato = "rin_chiamati"
    K.avviso("rin_avviso")
end

local lento, guasti, guarda_t, segni_t = 0, 0, 0, 0
function M.passo(p: string, op: any, x: number, y: number, z: number, dt: number, missione: boolean?)
    guarda_t += dt
    if guarda_t >= 0.25 then -- sempre, anche senza pattuglia: potrebbe essere quella chiesta e non ancora trovata
        guarda_t = 0
        segna_usate(p)
    end
    if guasti >= 5 then
        giro = nil -- niente pulsante
        return
    end
    giro = { p = p, op = op, x = x, y = y, z = z, d = if op then dist(x, y, op.covo.x, op.covo.y) else math.huge }
    pausa = math.max(0, pausa - dt)
    if op and op ~= turno.op then
        turno = { op = op, n = 0 }
        stato = nil
    end
    if sq or #da_togliere > 0 or chiesto_modello then
        lento += dt
        if lento >= 0.5 then
            lento = 0
            if sq and K.morto(p) then
                sciogli("sei a terra")
                stato = nil
            end
            togli_passo()
            lascia_modello()
        end
    end
    local s = sq
    -- la squadra che e' ancora con te vale per l'operazione nuova, quando arrivi
    if s and op and s.op ~= op and s.fase == "assalto" and (op.fase == "pronti" or op.fase == "assalto") and giro.d < M.VICINO and vivi(s) > 0 then
        local d = math.huge
        for _, a in s.agenti do
            if not a.caduto and K.esiste(a.h) then
                d = math.min(d, lontano_da(a.h, x, y))
            end
        end
        if d < 60 then
            log("la squadra e' ancora con te: vale per questa operazione")
            s.op, s.gang, s.spiegato, s.fin_t = op, nil, nil, nil
        end
    end
    if s then
        local finita = s.op ~= op or op.fase == "pulito" or op.fase == "rientro"
        s.finita = finita
        if finita and missione and s.fase == "assalto" then -- in una missione della storia non ci vengono
            congeda(s, "comincia una missione: se ne vanno")
        end
        if finita and not s.auto and not s.chiesto and #s.agenti == 0 then
            sciogli("operazione finita") -- non c'e' ancora niente in strada
        elseif s.fase ~= "congedo" and (s.auto or #s.agenti > 0) and (finita or s.fase == "assalto") then -- il congedo ha le sue regole
            -- a operazione finita (o se te ne vai lontano davvero) si tolgono quando non li hai piu' accanto
            local d = if s.auto and K.esiste(s.auto) and not (finita and usate[s.auto]) then lontano_da(s.auto, x, y) else math.huge
            for _, a in s.agenti do
                if K.esiste(a.h) then
                    d = math.min(d, lontano_da(a.h, x, y))
                end
            end
            if d > (if finita then LONTANO else 400) then
                sciogli("lontana da te")
                stato = nil
            end
        end
    end
    s = sq
    if s then
        s.t += dt
        s.orme_t = (s.orme_t or 0) - dt
        if s.orme_t <= 0 and s.fase ~= "congedo" then -- fin dalla chiamata: chi scende lontano riparte da uno di questi passi
            s.orme_t = 0.5
            traccia(s)
        end
        punta(s, giro, dt)
        FASI[s.fase](s, giro, dt)
        s = sq
        if s and s.op == op then
            stato = if s.fase == "guida" then "rin_arrivo"
                elseif s.fase == "scende" then "rin_posto"
                elseif s.fase == "congedo" then "rin_vanno"
                elseif s.fase == "assalto" then (if vivi(s) > 0 then "rin_posto" else "rin_caduti")
                else "rin_chiamati"
        end
    end
    segni_t += dt
    if segni_t >= 0.25 then
        segni_t = 0
        segni_passo()
    end
    guarda(p, op, dt)
end

-- Un errore imprevisto in un passo: si toglie la pattuglia e si chiude la chiamata, senza ripeterlo a ogni tick.
function M.guasto()
    guasti += 1
    if guasti == 5 then
        log("troppi errori: spenti fino al prossimo caricamento")
    end
    occhio = nil
    stato = "rin_fallita"
    sciogli("errore")
end

-- Script being unloaded: everything of ours goes now, in one go. With "shutdown" the game no longer answers.
function M.via(motivo: any)
    if motivo == "shutdown" then
        return
    end
    segna_usate(ultimo_p)
    sciogli("script scaricato")
    local primi, poi = {}, {}
    for _, e in da_togliere do
        table.insert(if e.tipo == "auto" then poi else primi, e)
    end
    da_togliere = {}
    for _, e in primi do
        togli(e.h)
    end
    for _, e in poi do
        if giocatore_su(e.h) then
            lascia(e.h)
        elseif K.esiste(e.h) and not (auto_vuota(e.h) and Veicoli.togli_auto(e.h)) then
            Veicoli.libera(e.h) -- non e' nostra, o gli agenti spariscono tra un attimo: la toglie il gioco quando sei lontano
        end
    end
    -- chi non e' ancora arrivato lo toglie la versione nuova (vise.hot); se lo script viene spento e basta, resta in gioco.
    -- In quel caso il modello non si lascia: il gioco lo sta ancora usando
    lascia_modello()
end

return M
