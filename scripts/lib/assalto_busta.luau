-- La paga in contanti: nella cassaforte dell'officina (l'oggetto e' di assalto_arredo.luau; fino al 28/12 era una busta sul banco). Solo Jason.
-- A mezzanotte D.da_pagare diventa D.busta, la parte che si puo' prendere (da_pagare resta il totale dovuto, busta compresa) e
-- D.busta_da = 1: Hargrove deve ancora dirlo. Prima il messaggio, poi il tasto. Quello che non sta in tasca resta li'.
-- K = log, D, T, soldi, salva, avviso(testo), Prompt, jason(p), esiste, morto, manda, in_coda(inizio),
-- scarta(inizio), tasca() (contanti addosso, o nil), dai_contanti(n), tasca_max
local M: any = {}
local K: any = nil

M.PUNTO = { x = -2380.10, y = 485.50, z = 2.35 } -- la cassaforte
local PROMPT = 25 -- metri

local prompt: number? = nil
local ritmo, controllo = 0, 0
local jason = false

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
local function via_prompt()
    if prompt then
        pcall(K.Prompt.remove, prompt)
        prompt = nil
    end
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
    if not (jason and libero and d < PROMPT and pronta()) then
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
        prompt = K.Prompt.at(M.PUNTO.x, M.PUNTO.y, M.PUNTO.z + 1.0, K.T("pr_busta"))
    end
    if prompt and K.Prompt.pressed(prompt) then
        if K.jason(p) == true then -- riletto adesso: mai a un altro personaggio
            prendi()
        end
    end
end
-- caricata un'altra partita
function M.scorda()
    via_prompt()
    jason = false
end
function M.via()
    via_prompt()
end

return M
