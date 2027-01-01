-- La paga in contanti: nella cassaforte DEL GIOCO dentro la roulotte di Balsero. Solo Jason. Quella cassaforte si guarda e basta: mai spostarla, fermarla,
-- cancellarla o prenderne possesso; il codice (sul foglietto sotto il banco, cambia ogni volta), i contanti e la pistola che ci sono dentro sono del gioco.
-- Il nostro tasto compare quando lo sportello e' aperto. Ma la paga non dipende mai solo da quello: se non si legge, o non si muove, dopo un po' che Jason
-- e' li' davanti il tasto c'e' lo stesso. Letto in gioco il 30/12: VISE::_POOL_FIND_NEAREST la trova (GET_CLOSEST_OBJECT_OF_TYPE no), e il giunto
-- dell'osso safe_door va da 0 (chiuso) a 0,93-1 (aperto).
-- A mezzanotte D.da_pagare diventa D.busta, la parte che si puo' prendere (da_pagare resta il totale dovuto, busta compresa) e
-- D.busta_da = 1: Hargrove deve ancora dirlo. Prima il messaggio, poi il tasto. Quello che non sta in tasca resta li'.
-- K = log, D, T, soldi, salva, avviso(testo), Prompt, jason(p), esiste, morto, manda, in_coda(inizio),
-- calmo() (il mondo non si sta caricando), scarta(inizio), tasca() (contanti addosso, o nil), dai_contanti(n), tasca_max
local M: any = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'
local K: any = nil

M.PUNTO = { x = -2675.27, y = 594.57, z = 3.02 } -- la cassaforte
M.MODELLO = "0x2801CE58677FBCA4" -- vise-validate: model-hash (prop_am_rob_safe_reinforced_medium_01a)
local PROMPT, GUARDA = 3, 12 -- metri: il tasto; da qui si guarda lo sportello
local TASTO = { x = -2675.27, y = 594.22, z = 3.74 } -- sul bordo davanti, in alto: sopra i contanti del gioco (chiesto dall'utente, 30/12)
local TIENI = 0.7 -- secondi con Y premuto: un tocco, magari per i contanti del gioco, non ritira la paga
local APERTO = 0.5 -- il giunto: per il gioco 0 e' chiuso
local MUTO, COMUNQUE = 20, 90 -- secondi li' davanti senza leggere lo sportello, o vedendolo sempre chiuso: il tasto lo stesso
local OSSO = 0x78A5C641 -- safe_door
local NESSUNO = string.rep("\0", 16)

local prompt: number? = nil
local ritmo, controllo = 0, 0
local jason = false
local C: any = {} -- la cassaforte: { h, osso, aperto = letture di fila, muto e davanti = secondi, lo_stesso, detto,
-- tenuto = secondi col tasto premuto, nil finche' non lo si vede lasciato; su = secondi da quando era premuto; rifai = toccato e basta }

function M.inizia(k: any)
    K = k
end
local function scrivi(t: string)
    K.log("busta: " .. t)
end
-- a mezzanotte; vero se c'e' qualcosa di nuovo
function M.mezzanotte(): boolean
    local D = K.D
    if D.da_pagare <= D.busta then
        return false
    end
    D.busta, D.busta_da = D.da_pagare, 1
    scrivi("pronta, " .. D.busta)
    return true
end
local function annuncia()
    local D = K.D
    K.scarta("ris_paga_") -- quello non ancora arrivato dice una cifra vecchia
    local tasca = K.tasca()
    local id = "ris_paga_3"
    if tasca and tasca + D.busta <= K.tasca_max then
        id = if D.giorni % 2 == 0 then "ris_paga_2" else "ris_paga_1"
    end
    D.busta_da = 0
    if not K.manda(id, { soldi = D.busta }) then
        D.busta_da = 1
    end
end
local function pronta(): boolean
    return K.D.busta > 0 and K.D.busta_da ~= 1 and not K.in_coda("ris_paga_")
end
local function prendi()
    local D = K.D
    local n, piena = K.dai_contanti(D.busta)
    if n <= 0 then
        K.avviso(K.T(if piena then "busta_piena" else "busta_no", K.soldi(K.tasca_max)))
        return
    end
    D.busta -= n
    D.da_pagare = math.max(D.busta, D.da_pagare - n)
    K.salva()
    scrivi("presi " .. n .. ", restano " .. D.busta)
    K.avviso(if D.busta > 0 then K.T("busta_resta", K.soldi(n), K.soldi(D.busta)) else K.T("busta_presa", K.soldi(n)))
end
-- il giunto dello sportello, o nil se non si legge
local function sportello(): number?
    local function sua(h: any): boolean
        if type(h) ~= "string" or h == NESSUNO or not K.esiste(h) then
            return false
        end
        local ok, m = Nativi.prova("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        return ok and type(m) == "string" and string.upper(m) == string.upper(M.MODELLO)
    end
    if C.h and not sua(C.h) then
        C.h, C.osso = nil, nil
    end
    if not C.h then
        local P, prima = M.PUNTO, NESSUNO
        for _ = 1, 3 do -- la piu' vicina a quel punto; se ce n'e' un'altra davanti, la seguente
            local ok, h = Nativi.severa("VISE::_POOL_FIND_NEAREST", "i32,f32,f32,f32,f32,h->h", 2, P.x, P.y, P.z, 1.0, prima)
            if not ok or type(h) ~= "string" or h == NESSUNO or h == prima then
                return nil
            elseif sua(h) then
                C.h = h
                break
            end
            prima = h
        end
    end
    if not C.h then
        return nil
    end
    if not C.osso then
        local ok, i = Nativi.severa("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", C.h, OSSO)
        if not ok or type(i) ~= "number" or i < 0 or i > 255 then
            return nil
        end
        C.osso = i
    end
    local okh, ha = Nativi.severa("OBJECT::_DOES_ENTITY_HAVE_OBJECT_JOINTS", "h->b", C.h)
    if not okh or ha ~= true then
        return nil
    end
    local okg, c_e = Nativi.severa("OBJECT::_HAS_ENTITY_OBJECT_JOINT", "h,i32->b", C.h, C.osso)
    if not okg or c_e ~= true then
        return nil
    end
    local ok, r = Nativi.severa("OBJECT::_GET_CURRENT_OBJECT_JOINT_OPEN_RATIO", "h,i32->f32", C.h, C.osso)
    return if ok and type(r) == "number" and r == r then r else nil
end
-- ogni mezzo secondo, con la paga pronta e Jason vicino
local function guarda(d: number, dt: number)
    local r = if K.calmo() then sportello() else nil
    local ora = r ~= nil and r > APERTO
    C.aperto = if ora then (C.aperto or 0) + 1 else 0 -- due di fila: appena il gioco la ricrea puo' rispondere a caso
    if d < PROMPT and K.calmo() then
        C.davanti = (C.davanti or 0) + dt
        C.muto = if r == nil then (C.muto or 0) + dt else 0
    end
    if not C.lo_stesso and C.aperto < 2 and ((C.muto or 0) >= MUTO or (C.davanti or 0) >= COMUNQUE) then
        C.lo_stesso = true
        scrivi("sportello " .. (if r == nil then "non letto" else "sempre chiuso") .. ": il tasto c'e' lo stesso")
    end
    local detto = if r == nil then "non letto" elseif ora then "aperto" else "chiuso"
    if C.detto ~= detto and (r ~= nil or C.muto == MUTO) then
        C.detto = detto
        scrivi("sportello " .. detto .. (if r then string.format(" (%.2f)", r) else ""))
    end
end
local function via_prompt()
    if prompt then
        pcall(K.Prompt.remove, prompt)
        prompt = nil
    end
end
-- il nostro tasto si vede
function M.tasto(): boolean
    return prompt ~= nil
end
-- vero quando Jason ha tenuto premuto abbastanza
local function tenuto(id: number, dt: number): boolean
    local giu = vise.input.pad_is_down("Y") or vise.input.is_down("F")
    local toccato = K.Prompt.pressed(id)
    if giu then
        C.su = 0
        C.rifai = C.rifai or toccato
        if C.tenuto then
            C.tenuto += dt
            if C.tenuto >= TIENI then
                C.tenuto = nil -- per la prossima va lasciato
                return true
            end
        end
        return false
    end
    C.tenuto, C.su = 0, (C.su or 1) + dt
    if toccato and C.su > 0.5 then
        return true -- un altro tasto, scelto nelle impostazioni del gioco: non si puo' contare, vale il tocco
    elseif toccato or C.rifai then
        C.rifai = nil
        via_prompt() -- il gioco lo da' per usato: se ne fa uno nuovo
    end
    return false
end
-- a ogni giro. libero = si legge che non c'e' una missione della storia
function M.passo(p: string, px: number, py: number, dt: number, libero: boolean)
    local d = math.sqrt((px - M.PUNTO.x) ^ 2 + (py - M.PUNTO.y) ^ 2)
    ritmo += dt
    if ritmo >= 0.5 then
        ritmo = 0
        jason = libero and (K.D.busta > 0) and not K.morto(p) and K.jason(p) == true
        if jason and K.D.busta_da == 1 then
            annuncia()
        end
    end
    if not (jason and libero and d < GUARDA and pronta()) then
        via_prompt()
        C = {}
        return
    end
    C.t = (C.t or 0.5) + dt
    if C.t >= 0.5 then
        guarda(d, C.t)
        C.t = 0
    end
    if d >= PROMPT or not (C.aperto >= 2 or C.lo_stesso) then
        via_prompt()
        C.tenuto, C.rifai = nil, nil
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
        prompt = K.Prompt.at(TASTO.x, TASTO.y, TASTO.z, K.T("pr_busta"))
    end
    if prompt and tenuto(prompt, dt) then
        if K.jason(p) == true then -- riletto adesso: mai a un altro personaggio
            prendi()
        end
    end
end
-- caricata un'altra partita
function M.scorda()
    via_prompt()
    jason, C = false, {}
end
function M.via()
    via_prompt()
end

return M
