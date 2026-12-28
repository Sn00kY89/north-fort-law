--!strict
-- Le chiamate al gioco di tutto il mod passano di qui. Una funzione che FALLISCE dentro il gioco (accesso a memoria sbagliata) una volta non si
-- chiama piu', da nessun modulo, finche' il gioco resta aperto: il 25/12 una chiamata cosi' ha bloccato e chiuso il gioco.
-- Un argomento rifiutato, un nome che non c'e', le funzioni non ancora pronte non contano: li' il gioco non e' stato toccato.
-- Chi chiama riceve la stessa risposta di prima, false e un testo, e fa quello che fa quando una lettura manca.
local M = {}

-- le risposte di VISE che non sono un errore dentro il gioco: quello e' "internal". Si ferma anche con una risposta mai vista
local INNOCUE = { invalid_arg = true, abi_mismatch = true, not_supported = true, not_found = true, unavailable = true, already_registered = true, out_of_memory = true }

local guasti: { [string]: string } = {}
local dette: { [string]: boolean } = {}

local function scrivi(t: string)
    pcall(vise.log, "assalto: nativi: " .. t)
end
local function ferma(nome: string, perche: string)
    guasti[nome] = perche
    scrivi(string.format("errore di %s: non la uso piu' (%s)", nome, string.sub(perche, 1, 120)))
end
local function guarda(nome: string, severa: boolean, ok: boolean, ...): (boolean, ...any)
    if not ok then
        local perche = tostring((...))
        local stato = string.match(perche, "native%.call failed: ([%w_]*)")
        if severa or stato ~= nil and not INNOCUE[stato] then
            ferma(nome, perche)
        elseif stato == "unavailable" and not dette[nome] and vise.native.available() then -- pronta e non risponde: da guardare
            dette[nome] = true
            scrivi(nome .. ": " .. string.sub(perche, 1, 120))
        end
    end
    return ok, ...
end

-- come pcall(vise.native.call, ...)
local MORTO = "ENTITY::IS_ENTITY_DEAD"
function M.prova(nome: string, firma: string, ...): (boolean, ...any)
    if guasti[nome] then
        if nome == MORTO then -- senza, Jason risulterebbe a terra per sempre e la gang battuta: si guarda la vita
            local ok, vita = M.prova("ENTITY::GET_ENTITY_HEALTH", "h->i32", ...)
            if ok and type(vita) == "number" then
                return true, vita <= 0
            end
        end
        return false, "ferma: " .. guasti[nome]
    end
    return guarda(nome, false, pcall(vise.native.call, nome, firma, ...))
end
-- per le funzioni sospette: qualunque errore la ferma
function M.severa(nome: string, firma: string, ...): (boolean, ...any)
    if guasti[nome] then
        return false, "ferma: " .. guasti[nome]
    end
    return guarda(nome, true, pcall(vise.native.call, nome, firma, ...))
end
-- come vise.native.call: se non va, errore
function M.chiama(nome: string, firma: string, ...): any
    local ok, r = M.prova(nome, firma, ...)
    if not ok then
        error(r, 0)
    end
    return r
end
function M.guasta(nome: string): boolean
    return guasti[nome] ~= nil
end
-- una di quelle senza cui il mod non puo' andare avanti
function M.ferme(): boolean
    return guasti["PLAYER::PLAYER_PED_ID"] ~= nil or guasti["ENTITY::GET_ENTITY_COORDS"] ~= nil or guasti["ENTITY::DOES_ENTITY_EXIST"] ~= nil
end
-- passano alla versione nuova dello script (vise.hot, assalto_rinforzi.luau)
function M.da_passare(): { [string]: string }
    return guasti
end
function M.riprendi(l: any)
    if type(l) == "table" then
        for nome, perche in l do
            guasti[tostring(nome)] = tostring(perche)
        end
    end
end

return M
