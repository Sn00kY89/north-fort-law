--!strict
-- Le voci registrate degli incontri con Hargrove: un file per battuta, scripts/assalto/voci/<id>.wav, dal punto del mondo in cui sta chi parla.
-- Una sola alla volta. Il sottotitolo e il passo del dialogo li tiene assalto_incontro.luau: qui si fa solo sentire la voce e si dice se suona.
-- Se manca qualcosa (file, audio di VISE, posizione, voci spente in F4) M.parti torna false e il dialogo va avanti coi sottotitoli.
local Nativi = require("assalto_nativi")

local M = {}

local CARTELLA = "assalto/voci/" -- dentro scripts/
local COME = { volume = 1, near = 3, far = 25 } -- provati in gioco il 26/12
local TETTO = 15 -- secondi: la battuta piu' lunga dura 8,9
local SUBITO = 0.3 -- finita prima di cosi' (la piu' corta dura 0,7) = non si e' sentita
local BUCO = 1.5 -- un giro lungo cosi' e' una pausa o un caricamento: la battuta va ridetta

-- le battute di Jason; le altre sono di Hargrove, dip_ del dipendente della Paradise Taxi (un uomo)
M.JASON = {
    inc_02 = true, inc_04 = true, inc_07 = true, inc_09 = true, inc_12 = true, inc_15 = true,
    acc_01 = true, rif_01 = true, bis_02 = true, bis_04 = true, dip_02 = true, dip_04 = true,
    gr2_00b = true, gr2_00d = true, gr2_02 = true, gr2_04 = true, gr2_06 = true, gr2_08 = true,
    gr3_00b = true, gr3_01 = true, gr3_03 = true, gr3_05 = true, gr3_07 = true,
    gr4_00b = true, gr4_00d = true, gr4_00f = true, gr4_02 = true, gr4_04 = true, gr4_06 = true, gr4_08 = true,
    gr5_00 = true, gr5_00c = true, gr5_00e = true, gr5_01 = true, gr5_03 = true, gr5_05 = true, gr5_07 = true, gr5_10 = true,
} :: { [string]: boolean }
-- mai a voce: gli ordini, che cambiano col covo
M.MUTE = { ord_ = true } :: { [string]: boolean }

local K: any = { log = function(_t: string) end, me = function(): string? return nil end, acceso = function(): boolean return true end }
local suono: any = nil -- { id, nome, h (chi parla), t }
local tolta = false -- fermata prima della fine
local guardata = false -- M.passo e' stato chiamato dall'ultimo M.controlla
local ascolto_rotto = false
local dette: { [string]: boolean } = {}

local function una_volta(chiave: string, testo: string)
    if not dette[chiave] then
        dette[chiave] = true
        K.log("voce: " .. testo)
    end
end
local function audio(): any
    local a = (vise :: any).audio
    if type(a) == "table" and type(a.play_at) == "function" and type(a.playing) == "function" and type(a.stop) == "function" then
        return a
    end
    una_volta("audio", "questa versione di VISE non ha l'audio per gli script: solo sottotitoli")
    return nil
end
local function posizione(h: any): (number?, number?, number?)
    if type(h) ~= "string" then
        return nil
    end
    local ok, x, y, z = Nativi.prova("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
    if ok and type(x) == "number" and type(y) == "number" and type(z) == "number" then
        return x, y, z
    end
    return nil
end
-- chi ascolta e' la telecamera, girata verso Jason
local function ascolta(a: any, jason: any)
    if ascolto_rotto or type(a.listener) ~= "function" then
        return
    end
    local ok, cx, cy, cz = Nativi.prova("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
    local x, y = posizione(jason)
    if not ok or type(cx) ~= "number" or type(cy) ~= "number" or type(cz) ~= "number" or not x or not y then
        return
    end
    local dx, dy = x - cx, y - cy
    if dx * dx + dy * dy < 0.01 then
        return
    end
    local ok2, err = pcall(a.listener, cx, cy, cz, math.atan2(-dx, dy)) -- radianti
    if not ok2 then
        ascolto_rotto = true
        una_volta("ascolto", "ascoltatore: " .. tostring(err))
    end
end

function M.inizia(k: any)
    K = k
end
function M.ferma()
    local s = suono
    suono = nil
    if not s then
        return
    end
    tolta = true
    local ok, err = pcall(function()
        (vise :: any).audio.stop(s.id)
    end)
    if not ok then
        una_volta("stop", "non si ferma: " .. tostring(err))
    end
end
-- comincia la voce di una battuta, detta da Hargrove (h) o da Jason. false = solo il sottotitolo
function M.parti(id: string, h: string?): boolean
    M.ferma()
    tolta = false
    if M.MUTE[string.sub(id, 1, 4)] or not K.acceso() then
        return false
    end
    local a = audio()
    if not a then
        return false
    end
    local jason = K.me()
    local chi = if M.JASON[id] then jason else h
    local x, y, z = posizione(chi)
    if not x then
        una_volta(id, id .. ": non leggo dov'e' chi parla")
        return false
    end
    ascolta(a, jason)
    local ok, n = pcall(a.play_at, CARTELLA .. id .. ".wav", x, y, z, COME)
    if not ok or not n then
        una_volta(id, id .. ": non parte: " .. (if not ok then string.sub(tostring(n), 1, 120) else "file mancante o non leggibile, o troppi suoni"))
        return false
    end
    suono, guardata = { id = n, nome = id, h = chi, t = 0 }, true
    return true
end
-- a ogni giro, mentre qualcuno aspetta la voce: "suona", "finita", "muta" se e' finita o si e' rotta appena partita, o "tolta" se si e' fermata prima (allora la battuta va ridetta)
function M.passo(dt: number): string
    guardata = true
    local s = suono
    if s and dt > BUCO then
        M.ferma()
    elseif s then
        local a = (vise :: any).audio
        s.t += dt
        local ok, si = pcall(a.playing, s.id)
        if ok and si == true and s.t <= TETTO then
            local x, y, z = posizione(s.h)
            if x and type(a.move) == "function" then
                local ok2, err = pcall(a.move, s.id, x, y, z)
                if not ok2 then
                    una_volta("move", "non segue chi parla: " .. tostring(err))
                end
            end
            ascolta(a, K.me())
            return "suona"
        elseif not ok or si == true then
            una_volta("fine", s.nome .. ": " .. (if ok then "suona da troppo, la fermo" else tostring(si)))
            M.ferma()
        end
        suono, tolta = nil, false
        if s.t < SUBITO then
            una_volta("muta " .. s.nome, s.nome .. ": finita appena partita, resta il sottotitolo")
            return "muta"
        end
    end
    return if tolta then "tolta" else "finita"
end
-- "Nomi dei parlanti" (Impostazioni > Interfaccia del gioco). Nessuna funzione lo dice: si legge dove lo tiene il gioco 1.0.2.1, da dove leggono anche
-- le sue funzioni sulle impostazioni (visto in gioco il 27/12: 1 = si', 0 = no, cambia uscendo dal menu). Si legge soltanto, e solo se la struttura e'
-- quella: con un altro gioco, o se non si legge, niente nomi, come prima
local TIENE, TIPO, NOMI = 0xAAD3CE0, 0x6194CC0, 0xBB8
local ultimo: boolean? = nil
local function indirizzo(a: number): number
    local b = (vise :: any).memory.read(a, 8)
    local n = if b then buffer.readu32(b, 4) * 4294967296 + buffer.readu32(b, 0) else 0
    assert(n >= 65536 and n < 2 ^ 47, "indirizzo non valido")
    return n
end
function M.nomi(): boolean
    local ok, si = pcall(function(): boolean
        local ok1, base = Nativi.prova("VISE::_GAME_IMAGE_BASE", "->u64")
        local b = if ok1 then tonumber(base) else nil
        assert(b and b >= 65536, "inizio del gioco non letto")
        local o = indirizzo(indirizzo(b + TIENE) + 8)
        assert(indirizzo(o) == b + TIPO, "struttura diversa")
        local v = (vise :: any).memory.read(o + NOMI, 1)
        local n = if v then buffer.readu8(v, 0) else 2
        assert(n <= 1, "valore diverso da si' e no")
        return n == 1
    end)
    if not ok then
        una_volta("nomi", "\"Nomi dei parlanti\" non si legge, sottotitoli senza nome: " .. string.sub(tostring(si), 1, 120))
        return false
    elseif si ~= ultimo then
        ultimo = si
        K.log("voce: nomi dei parlanti: " .. (if si then "si'" else "no"))
    end
    return si
end
-- il nome da mettere davanti al sottotitolo; nil = nelle impostazioni e' spento
function M.parlante(id: string, T: (string) -> string): string?
    if not M.nomi() then
        return nil
    end
    return if M.JASON[id] then "Jason" elseif string.sub(id, 1, 4) == "dip_" then T("nome_dip") else "Hargrove" -- scritti come fa il gioco: "Poliziotto: ..." (foto del 27/12)
end
-- una volta per giro, qualunque cosa succeda nel resto: se nessuno segue piu' la voce (caricamento, errore, modulo spento) si ferma
function M.controlla()
    if suono and not guardata then
        M.ferma()
    end
    guardata = false
end

return M
