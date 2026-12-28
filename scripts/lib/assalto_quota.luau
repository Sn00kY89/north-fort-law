-- La quota di Jason nella Paradise Taxi: 1.000 dollari per ogni mezzanotte di gioco, da quando l'introduzione e' finita (fase attivo),
-- con un bonifico BuckMe: la transazione del gioco (VISE::_BANK_CREDIT), che rispetta il limite del conto. Mai in tasca, mai _ADD_CASH.
-- D.quota = { g = l'ultimo giorno gia' contato (adesso() a mezzanotte), dovuti = dollari da versare }. Senza la chiave si comincia da oggi.
-- Orologio indietro: g resta il giorno piu' alto gia' contato, quelli prima non si pagano di nuovo; dopo 7 mezzanotti passate cosi'
-- (un'altra partita, un orologio cambiato apposta) si riparte da adesso. q.u = ultimo giorno visto intanto, q.notti = quante.
-- Il giorno si conta con chiunque, fuori dalle missioni; si versa e si scrive solo con Jason libero e vivo.
-- K = log, D, salva, call, adesso() -> minuti o nil, passati(a, b), manda, jason(p), morto(p)
local M: any = {}
local K: any = nil

local NOTTI = 7
local AL_GIORNO, MASSIMO = 1000, 7000 -- dollari: ogni giorno; arretrati al massimo
local RIPROVA = 60 -- secondi: conto pieno o non pronto
local GIORNO = 24 * 60
local ritmo, attesa = 0, 0
local visto: number? = nil -- il giorno dell'ultima lettura: vale solo se si legge due volte uguale (durante un caricamento salta)
local detto = "" -- l'ultimo rifiuto scritto nel log: uno uguale non si ripete

function M.inizia(k: any)
    K = k
end
-- un'altra partita
function M.scorda()
    ritmo, attesa, visto, detto = 0, 0, nil, ""
end

local function versa(q: any)
    local chiesti = q.dovuti
    local oks, posto = K.call("VISE::_BANK_ROOM", "->i64")
    local ok, messi = K.call("VISE::_BANK_CREDIT", "i64->i64", chiesti)
    if not ok or type(messi) ~= "number" then
        messi = -1
    end
    if messi > 0 then -- prima il conto e il salvataggio, poi il resto
        q.dovuti = math.max(0, chiesti - messi)
        K.salva()
    end
    local riga = string.format("quota: chiesti %d, versati %d, posto sul conto %s", chiesti, messi, if oks then tostring(posto) else "?")
    if messi > 0 or riga ~= detto then
        K.log(riga)
    end
    detto = riga
    if q.dovuti > 0 then -- 0 = conto pieno, -1 = non pronto: restano dovuti
        attesa = RIPROVA
    end
    if messi > 0 then
        K.manda(if chiesti <= AL_GIORNO then "taxi_paga_1" else "taxi_paga_giorni", { soldi = messi })
    end
end

function M.passo(p: string, dt: number, libero: boolean)
    if not K then
        return
    end
    ritmo += dt
    if ritmo < 2 then
        return
    end
    attesa -= ritmo
    ritmo = 0
    local D = K.D
    if not libero or D.intro.fase ~= "attivo" or D.intro.vet == 1 then -- vet: non ha mai accettato l'offerta, non e' socio
        visto = nil
        return
    end
    local t = K.adesso()
    if not t then
        return
    end
    local oggi = t - t % GIORNO
    if oggi ~= visto then
        visto = oggi
        return
    end
    local q = D.quota
    if not q then
        D.quota = { g = oggi, dovuti = 0 }
        K.salva()
        return
    end
    local n = K.passati(q.g, oggi) // GIORNO
    if n > 0 then
        q.u, q.notti = nil, nil
        q.g, q.dovuti = oggi, math.min(MASSIMO, q.dovuti + n * AL_GIORNO)
        attesa = 0
        K.log("quota: giorni passati " .. n .. ", da versare " .. q.dovuti)
        K.salva()
    elseif oggi == q.g then
        q.u, q.notti = nil, nil
    elseif oggi ~= q.u then -- indietro
        q.notti = (q.notti or 0) + (if q.u and K.passati(q.u, oggi) > 0 then 1 else 0)
        q.u = oggi
        if q.notti >= NOTTI then
            K.log("quota: orologio indietro da " .. NOTTI .. " notti, si riparte da oggi")
            q.g, q.u, q.notti = oggi, nil, nil
        end
        K.salva()
    end
    if q.dovuti > 0 and attesa <= 0 and K.jason(p) == true and not K.morto(p) then
        versa(q)
    end
end

return M
