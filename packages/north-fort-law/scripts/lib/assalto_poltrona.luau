--!strict
-- La poltrona di vimini nella roulotte di Balsero (posto e modello scelti dall'utente in gioco, 01/01/2027): un tasto per sedersi, per chiunque stia giocando.
-- La posa e' quella che il gioco usa per i suoi riposi, quindi da seduti lo script Sit Anywhere, se c'e', fa passare il tempo col suo tasto.
-- Ci si alza muovendosi o con lo stesso tasto; da soli se succede qualcosa. I comandi non si bloccano mai. Se il gioco ha un suo punto di seduta sulla
-- poltrona si usa quello. Prima ci va a piedi; se il mobile lo ferma davanti (visto in gioco il 01/01/2027: a 0,80 e 0,93 m) il gioco ce lo mette, come fa
-- Sit Anywhere. Se non riesce nemmeno cosi' si annulla.
-- K = log, T, Prompt, calmo(), c_e() (la poltrona e' li'), occupato() (assalto, vestiti o un altro tasto nostro), mano(p), vicini(p), morto(p),
-- cede() (toglie il tasto della tenuta: mai due insieme)
local M: any = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'
local K: any = nil

M.MOBILE = { nome = "poltrona", modello = "0x39A33D9680E1ACBC", x = -2673.30, y = 584.80, z = 3.02, yaw = -128.8 } -- vise-validate: model-hash (prop_am_chair_wicker_06a)
local POSA = 0xC14878ED -- characters dps sit chair female average
-- Dal log di Homestead, stesso modello nella casa di Key Lento (01/01/2027): mobile girato di 105 gradi, Jason seduto verso 4,97 rad = 285: il davanti e' -Y.
-- Il posto era a z 6,43 e il pavimento li' e' a 5,98 (interruttori e frigo nello stesso log): 0,45 sopra; il tasto altri 0,45. DA VEDERE IN GIOCO: avanti o
-- indietro non si sa, perche' il log non dice dov'era il centro del mobile. Si cambia AVANTI; se affonda o galleggia ALTO; se e' storto GIRO
local AVANTI, ALTO, GIRO = 0, 0.45, 180 -- metri verso il davanti; metri dal piede del mobile; gradi da aggiungere a quelli del mobile
local TASTO = 0.9 -- metri dal piede
local PASSO, LARGO = 1.7, 1.1 -- metri davanti e di lato
-- Secondi per arrivare a piedi al punto del gioco: e' la strada buona (con Sit Anywhere 3,1 s, 01/01/2027). Quelli per il posto nostro; i primi, in cui puo' solo girarsi; poi quanti senza avvicinarsi, a meno di
-- tanti metri: lo ferma il mobile
local SUO, PIEDI, GIRARSI, FERMO, ACCANTO = 5, 4, 2, 1, 1.2
local TOGLIE, MESSO, VOLTE = 3, 2.5, 2 -- secondi perche' finisca il compito di prima; secondi per la posa dopo averlo messo li'; quante volte
local SEDUTO, ALTEZZA = 0.6, 0.4 -- metri dal posto, in piano e in altezza (in piedi e' circa 0,55 piu' in alto)
local USCITA, DENTRO = 1.5, 0.35 -- secondi dopo essersi alzato; piu' vicino di cosi' al centro del mobile puo' essere incastrato
-- Le pose da seduto di chi gioca che possono stare su una poltrona (lista di ViceHook; Sit Anywhere le riconosce tutte per far passare il tempo). Sulla poltrona
-- il gioco ha la quarta: sedia, poltrona, panca, panca senza schienale, sedia da giardino
local POSE = { [0xC14878ED] = true, [0xBB88C18B] = true, [0x17B79495] = true, [0xC5704764] = true, [0x892A5018] = true }
local COLPO = 25 -- punti di vita persi in 0,3 s: di meno e' la sigaretta, che lo faceva alzare (visto in gioco il 01/01/2027). Chi lo attacca lo vede guaio()
local ALZARSI = 3 -- secondi per alzarsi da solo, con quello che ha in mano; poi la posa gli si toglie
local PAUSA = 2 -- secondi senza tasto dopo essersi alzato
local SPARI = 24 -- persone piu' vicine da guardare

do
    local q = M.MOBILE
    local a = math.rad((q.yaw + GIRO) % 360)
    local vx, vy = -math.sin(a), math.cos(a) -- dove guarda chi e' seduto
    M.POSTO = { x = q.x + vx * AVANTI, y = q.y + vy * AVANTI, z = q.z + ALTO, verso = a, vx = vx, vy = vy, posa = POSA }
end

-- chi si siede: { p, t, seduto, vita, perso, posto, suo = e' il punto del gioco, fase, ft = secondi nella fase, volte = messo li', minimo e da = la distanza piu' piccola e quando }
local C: any = nil
local alzato: number? = nil -- secondi da quando si e' alzato: poi si guarda se e' uscito dal mobile
local uscita: any = nil -- si sta alzando: { p, t, posa }
local prompt: number? = nil
local ritmo, pausa, puo = 0, 0, false

function M.inizia(k: any)
    K = k
end
local function scrivi(t: string)
    K.log("poltrona: " .. t)
end
local function chiedi(nome: string, firma: string, ...): any
    local ok, r = Nativi.prova(nome, firma, ...)
    return if ok then r else nil
end
local function via_prompt()
    if prompt then
        pcall(K.Prompt.remove, prompt)
        prompt = nil
    end
end
-- il nostro tasto si vede, o qualcuno e' seduto: gli altri aspettano
function M.tasto(): boolean
    return prompt ~= nil or C ~= nil or uscita ~= nil
end
local function mostra(chiave: string): boolean -- vero se premuto
    if prompt and not K.Prompt.exists(prompt) then -- il gioco puo' toglierlo da solo
        prompt = nil
    end
    if not prompt then
        K.cede()
        prompt = K.Prompt.at(M.POSTO.x, M.POSTO.y, M.MOBILE.z + TASTO, K.T(chiave))
    end
    if prompt and K.Prompt.pressed(prompt) then
        via_prompt()
        return true
    end
    return false
end
local function si_muove(): boolean
    local I = vise.input
    return (math.abs(I.pad_axis("LX")) > 0.5 or math.abs(I.pad_axis("LY")) > 0.5 or I.is_down("W") or I.is_down("A") or I.is_down("S") or I.is_down("D"))
        and chiedi("MISC::_GET_PAUSE_STATE_FLAGS", "->b") ~= true -- in pausa si muove nel menu
end
local function telefono(): boolean
    local ok, si = pcall(function()
        return (vise :: any).gameui.phone.is_open()
    end)
    return ok and si == true
end

local function posa_di(p: string): boolean? -- nil = non si legge
    return chiedi("PED::IS_PED_USING_SCENARIO_HASH", "h,u32->b", p, C.posto.posa)
end
-- gioco = puo' avergli gia' dato altro da fare (missione, scena, morte): si toglie solo la nostra posa, se c'e' ancora
-- calmo = l'ha deciso lui: si alza col gesto del gioco, e la sigaretta gli resta in mano (utente, 01/01/2027: CLEAR_PED_TASKS gliela toglieva)
local function alza(perche: string, gioco: boolean?, calmo: boolean?)
    via_prompt()
    local p, posa = C.p, posa_di(C.p)
    if calmo and C.seduto and posa == true and Nativi.prova("PED::SET_PED_SHOULD_PLAY_NORMAL_SCENARIO_EXIT", "h->", p) then
        uscita = { p = p, t = 0, posa = C.posto.posa }
        C, pausa, puo = nil, PAUSA, false
        scrivi("in piedi: " .. perche)
        return
    end
    local nostra = posa == true or not gioco and (posa == nil or not C.seduto)
        or not C.seduto and chiedi("TASK::PED_HAS_USE_SCENARIO_TASK", "h->b", p) == true -- ci stava ancora andando
    C, pausa, puo = nil, PAUSA, false
    if nostra and chiedi("ENTITY::DOES_ENTITY_EXIST", "h->b", p) ~= false then
        chiedi("TASK::CLEAR_PED_TASKS", "h,b,b->", p, true, false)
    end
    scrivi("in piedi: " .. perche)
    alzato = 0
end
-- si sta alzando da solo. Se dopo un po' e' ancora in posa, gliela si toglie
local function esce(p: string, dt: number, libero: boolean)
    local u = uscita
    u.t += dt
    if p ~= u.p or not libero or K.morto(p) then
        uscita = nil -- adesso lo guida il gioco
        return
    elseif ritmo ~= 0 then
        return
    end
    local posa = chiedi("PED::IS_PED_USING_SCENARIO_HASH", "h,u32->b", p, u.posa)
    if posa ~= false and u.t < ALZARSI then
        return
    end
    uscita, pausa, alzato = nil, PAUSA, 0
    if posa ~= false then
        chiedi("TASK::CLEAR_PED_TASKS", "h,b,b->", p, true, false)
    end
    scrivi(string.format("alzato in %.1f s%s", u.t, if posa == false then "" else ", tolta la posa"))
end
-- perche' non si puo' stare seduti adesso
local function guaio(p: string): string?
    if chiedi("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", p) ~= 0 then
        return "ricercato"
    elseif chiedi("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false) ~= false then
        return "in auto"
    elseif chiedi("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b") ~= false then
        return "scena"
    elseif chiedi("PED::IS_PED_SHOOTING", "h->b", p) ~= false then
        return "spara"
    end
    for i, h in K.vicini(p) do
        if i > SPARI then
            break
        elseif chiedi("PED::IS_PED_SHOOTING", "h->b", h) == true or chiedi("PED::IS_PED_IN_COMBAT", "h,h->b", h, p) == true then
            return "qualcuno spara o attacca"
        end
    end
    return nil
end
local function davanti(px: number, py: number, pz: number): boolean
    local P = M.POSTO
    local dx, dy = px - P.x, py - P.y
    local avanti, lato = dx * P.vx + dy * P.vy, dx * P.vy - dy * P.vx
    return avanti > 0 and avanti < PASSO and math.abs(lato) < LARGO and math.abs(pz - M.MOBILE.z - 1) < 1.2
end

-- I punti di seduta del gioco li' intorno. Il gioco fa l'elenco e scrive solo il suo indirizzo: quanti a +8, grandezza di uno a +0x10, i punti da +0x28.
-- Vale solo in questo giro, quindi si copia subito. Forma letta in Sit Anywhere
local detti = false
local function punti(): { string }
    local l, out, q = {}, buffer.create(64), M.MOBILE
    local n = chiedi("TASK::GET_SCENARIO_POINTS_IN_AREA", "v3,f32,buf->i32", q.x, q.y, q.z + ALTO, 1.2, out)
    local dove = buffer.readu32(out, 4) * 4294967296 + buffer.readu32(out, 0)
    if type(n) ~= "number" or n <= 0 or dove < 65536 then
        return l
    end
    local function leggi(a: number, quanti: number): buffer?
        local ok, m = pcall(function()
            return (vise :: any).memory.read(a, quanti)
        end)
        return if ok and type(m) == "buffer" and buffer.len(m) >= quanti then m else nil
    end
    local testa = leggi(dove, 0x28)
    if not testa or buffer.readu32(testa, 0x10) ~= 16 then
        scrivi("elenco dei punti del gioco non riconosciuto")
        return l
    end
    n = math.min(n, buffer.readu32(testa, 8), 64)
    local m = if n > 0 then leggi(dove + 0x28, n * 16) else nil
    for i = 0, if m then n - 1 else -1 do
        local h = buffer.readstring(m :: buffer, i * 16, 16)
        if vise.native.handle_valid(h) == true then
            table.insert(l, h)
        end
    end
    return l
end
-- il punto del gioco sulla poltrona, se c'e': { x, y, z, verso, posa }
local function punto(): any
    local q, mio, meglio, vicino = M.MOBILE, M.POSTO, nil, 0.7
    for _, h in punti() do
        local tipo = chiedi("TASK::_GET_SCENARIO_TYPE_OF_POINT", "h->u32", h)
        local ok, x, y, z = Nativi.prova("TASK::_SCENARIO_POINT_GET_COORDS", "h,b->v3", h, true)
        local verso = chiedi("TASK::_GET_SCENARIO_POINT_DIRECTION", "h,b->f32", h, true)
        if type(tipo) == "number" and ok and type(x) == "number" and type(verso) == "number" then
            local d, alto = math.sqrt((x - q.x) ^ 2 + (y - q.y) ^ 2), z - q.z
            if not detti then
                scrivi(string.format("punto del gioco 0x%08X a %.2f m dal centro, %.2f m da terra, verso %.2f", tipo, d, alto, verso))
            end
            local girato = math.abs((verso - mio.verso + math.pi) % (2 * math.pi) - math.pi)
            if d < vicino and alto > 0.15 and alto < 0.8 and (POSE[tipo] or girato < 1) then -- uno che non si conosce vale solo se guarda avanti
                meglio, vicino = { x = x, y = y, z = z, verso = verso, posa = if POSE[tipo] then tipo else POSA }, d
            end
        end
    end
    detti = true
    return meglio
end

-- persona, posa, posto, verso, durata (-1 = finche' non si toglie), col gesto per sedersi, messo li' di colpo, altro
local function ordine(p: string, P: any, salta: boolean): boolean
    local ok, e = Nativi.prova("TASK::TASK_START_SCENARIO_AT_POSITION", "h,u32,v3,f32,i32,b,b,u32,f32,b->", p, P.posa, P.x, P.y, P.z, P.verso, -1, not salta, salta, 0, -1, false)
    if not ok then
        scrivi("rifiutata: " .. tostring(e))
    end
    return ok
end
local function siedi(p: string)
    local suo = punto()
    local P = suo or M.POSTO
    if not ordine(p, P, false) then
        pausa = PAUSA
        return
    end
    C = { p = p, t = 0, posto = P, suo = suo ~= nil, fase = "a piedi", ft = 0, volte = 0, vita = chiedi("ENTITY::GET_ENTITY_HEALTH", "h->i32", p) }
    scrivi("ci va a piedi, " .. (if suo then string.format("punto del gioco, posa 0x%08X", P.posa) else "posto nostro"))
end
-- non ancora seduto: d e alto = metri dal posto; passa da una fase all'altra
local function prova_a_sedersi(c: any, p: string, d: number, alto: number, posa: boolean?)
    local function fase(f: string)
        scrivi(string.format("%s, %.1f s: a %.2f m dal posto, %.2f m in altezza, posa %s; ora: %s", c.fase, c.ft, d, alto, tostring(posa), f))
        c.fase, c.ft = f, 0
    end
    if c.fase ~= "si toglie" and posa == true and d < SEDUTO and math.abs(alto) < ALTEZZA then
        fase("seduto")
        c.seduto = true
    elseif c.fase == "si toglie" then
        if c.ft >= TOGLIE or chiedi("TASK::PED_HAS_USE_SCENARIO_TASK", "h->b", p) == false then
            c.volte += 1
            if c.volte == VOLTE then -- l'ultima col posto nostro
                c.posto = M.POSTO
            end
            fase("messo li'")
            if not ordine(p, c.posto, true) then
                alza("non si siede")
            end
        end
    else
        if not c.minimo or d < c.minimo - 0.05 then
            c.minimo, c.da = d, c.ft
        end
        local a_piedi = c.fase == "a piedi"
        if c.ft < (if not a_piedi then MESSO elseif c.suo then SUO else PIEDI) and not (a_piedi and not c.suo and d < ACCANTO and c.ft - math.max(c.da, GIRARSI) >= FERMO) then
            return
        elseif c.volte >= VOLTE then
            alza(string.format("non si siede: a %.2f m dal posto, %.2f m in altezza, posa %s", d, alto, tostring(posa)))
        else
            fase("si toglie")
            chiedi("TASK::CLEAR_PED_TASKS", "h,b,b->", p, true, false) -- il gioco non prende una posa nuova finche' c'e' quella di prima
        end
    end
end
local function segui(p: string, px: number, py: number, pz: number, dt: number, libero: boolean)
    local c = C
    c.t += dt
    c.ft += dt
    if p ~= c.p then -- un altro personaggio: il primo lo guida gia' il gioco
        via_prompt()
        C = nil
        return
    elseif K.morto(p) then
        alza("a terra", true)
        return
    elseif not libero then
        alza("missione", true)
        return
    end
    local aperto = telefono() -- col telefono in mano la levetta e il tasto sono suoi
    if not aperto and si_muove() then
        alza(if c.seduto then "si muove" else "si muove prima di sedersi", false, true)
        return
    end
    if ritmo == 0 then
        local vita = chiedi("ENTITY::GET_ENTITY_HEALTH", "h->i32", p)
        local no = if vita and c.vita and c.vita - vita >= COLPO then "colpito" elseif K.occupato() then "altro da fare" elseif not K.c_e() then "la poltrona non c'e' piu'" else guaio(p)
        if vita and c.vita and vita < c.vita and not no and not c.fumo then
            c.fumo = true
            scrivi(string.format("vita da %d a %d, resta seduto", c.vita, vita))
        end
        c.vita = vita or c.vita
        if no then
            alza(no, no == "scena")
            return
        end
        local P = c.posto
        local d = math.sqrt((px - P.x) ^ 2 + (py - P.y) ^ 2)
        local posa = posa_di(p)
        if not c.seduto then
            prova_a_sedersi(c, p, d, pz - P.z, posa)
            if not C then
                return
            end
        elseif posa ~= nil then
            c.perso = if posa then 0 else (c.perso or 0) + 1
            if c.perso >= 3 then -- l'ha tolta il gioco, o un altro script: non gli si toglie quello che sta facendo adesso
                via_prompt()
                C, pausa, puo = nil, PAUSA, false
                scrivi("la posa e' finita da sola")
                return
            end
        end
    end
    if not c.seduto or aperto then
        via_prompt()
    elseif mostra("pr_alzati") then
        alza("tasto", false, true)
    end
end

-- a ogni giro, dopo gli altri tasti. libero = si legge che non c'e' una missione della storia
function M.passo(p: string, px: number, py: number, pz: number, dt: number, libero: boolean)
    ritmo += dt
    if ritmo >= 0.3 then
        ritmo = 0
    end
    if C then
        segui(p, px, py, pz, dt, libero)
        return
    elseif uscita then
        esce(p, dt, libero)
        return
    end
    if alzato then
        alzato += dt
        if alzato >= USCITA then
            alzato = nil
            local d = math.sqrt((px - M.MOBILE.x) ^ 2 + (py - M.MOBILE.y) ^ 2)
            if d < DENTRO then -- shortcut: si scrive e basta, da spostare se in gioco resta incastrato
                scrivi(string.format("alzato ma ancora a %.2f m dal centro", d))
            end
        end
    end
    pausa = math.max(0, pausa - dt)
    if pausa > 0 or not libero or not davanti(px, py, pz) then
        via_prompt()
        puo = false
        return
    end
    if ritmo == 0 then
        puo = K.calmo() and not K.morto(p) and not K.occupato() and K.c_e() and not telefono() and K.mano(p) == nil
            and chiedi("PED::IS_PED_ON_FOOT", "h->b", p) == true and chiedi("TASK::PED_HAS_USE_SCENARIO_TASK", "h->b", p) == false and guaio(p) == nil
    end
    if not puo then
        via_prompt()
    elseif mostra("pr_siedi") then
        siedi(p)
    end
end
-- script fermato, un'altra partita, si ricomincia da zero: chi e' ancora in quella posa si alza
function M.via()
    if C then
        alza("script fermato, o partita cambiata")
    end
    via_prompt()
    if uscita and chiedi("PED::IS_PED_USING_SCENARIO_HASH", "h,u32->b", uscita.p, uscita.posa) == true then -- non resta seduto senza piu' il tasto
        chiedi("TASK::CLEAR_PED_TASKS", "h,b,b->", uscita.p, true, false)
    end
    uscita = nil
    pausa, puo, detti, alzato = 0, false, false, nil
end

return M
