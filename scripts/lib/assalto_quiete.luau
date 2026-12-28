-- Prima di far arrivare Hargrove, a ogni incontro: attorno al posto c'e' qualcuno di ostile? Il gioco ha i suoi eventi casuali.
-- Degli eventi del gioco si legge soltanto: non si ferma e non si segna niente.
-- lotta = qualcuno spara o si batte: si aspetta finche' dura. armati = in piedi con un'arma, di una gang nota, o in guerra con Jason: potrebbe essere
-- gente che sta sempre li', quindi vale al massimo ARMATI secondi. Morti, fuori gioco e polizia non contano. Le missioni le ferma gia' assalto_intro.luau.
-- Durante la scena (scena = true) si e' piu' stretti: contro Jason fin qui a RAGGIO, tra altri fino a TRA_LORO, e un combattimento deve risultare in due giri di
-- fila; alla prima lettura e' "forse". Gli spari bastano una volta. Un animale conta solo se attacca Jason.
-- I passanti a pochi metri da Hargrove, invece, si mandano via a piedi: un compito e basta. Restano del gioco, mai presi ne' cancellati.
local M: any = {}
local K: any, base: any, nostro: any, in_vista: any = nil, nil, nil, nil

local RAGGIO, PIANO = 60, 12 -- metri attorno al posto; metri di dislivello (la strada sotto un tetto non conta)
local TRA_LORO = 30 -- metri: durante la scena, una lotta che non riguarda Jason
local CALMA, ARMATI, OCCHI = 20, 90, 60 -- secondi: di quiete prima che arrivi; quanto si crede ad "armati"; Jason che continua a guardare li'
local LONTANO = 80 -- metri: da qui puo' comparire anche se Jason guarda
local LI = 90 -- metri: Jason e' li' ad aspettarlo (al primo incontro la Stanier e' a 41 metri da Hargrove)
local ODIO = 5 -- PED::GET_RELATIONSHIP_BETWEEN_PEDS, come in GTA V: DA VEDERE in gioco
local COPPIE = 5 -- persone tra cui si guarda se si battono tra loro
local PASSO, POCHE = 12, 8 -- persone lette per volta; fin qui anche nello stesso giro dell'elenco
local TRATTENUTO = 300 -- secondi con Jason li' e Hargrove che non puo' venire: poi la via d'uscita che ha gia' ogni incontro
-- passanti: metri da Hargrove e di dislivello; da qui e' andato via; dove si mandano; ordini a testa; secondi tra due allo stesso; righe di log per posto
local VICINI, STESSO, FUORI, META, TENTATIVI, ATTESA, RIGHE = 15, 2.5, 25, 38, 3, 8, 24
local ANGOLI = { 0, 40, -40, 80, -80 } -- gradi, rispetto alla direzione opposta a Hargrove
local VUOTO, salvo = string.rep("\0", 16), buffer.create(32)
-- i protagonisti non sono passanti: player_story000_00 e _01, tutti i loro corpi nell'elenco di Kerosene (peds.txt)
local LUCIA, JASON = "0x6B13B6B43F959856", "0xFBF1DAE41545B75D" -- vise-validate: model-hash

-- { x, y, t, giro, letto, cosa, visti, visto, calmo, ev, occhi, basta, tratt }; ore = orologio, detti = lotte scritte, scena = come si e' guardato, sospetto = una prima lettura, da = distanze dell'ultimo giro,
-- folla = passanti da mandare via, via = quelli gia' mandati { k, fino, a, m, fatto, vaga, basta }, salta = da non toccare, fino a quando
local S: any = {}

local function scrivi(t: string)
    K.log("quiete: " .. t)
end
-- perche' conta come armato, o nil
local function armato(h: string, p: string): string?
    local r = base.numero("PED::GET_RELATIONSHIP_BETWEEN_PEDS", "h,h->u32", h, p)
    if r == ODIO then
        return "in guerra con Jason"
    elseif K.gang and K.gang(h) then
        return "di una gang"
    elseif (r == nil or r > 2) and base.chiedi("WEAPON::IS_PED_ARMED", "h,i32->b", h, 6) == true then -- fino a 2 e' un amico
        return "con un'arma, rapporto " .. tostring(r)
    end
    return nil
end
-- chi e' stato: una riga, finche' non smette per venti secondi. true = scritta
local function chi(cosa: string, h: string, p: string, H: any, perche: string): boolean
    S.detti = S.detti or {}
    local ultima = S.detti[cosa .. h]
    S.detti[cosa .. h] = S.ore
    if ultima and S.ore - ultima < 20 then
        return false
    end
    local x, y = base.pos(h)
    scrivi(string.format("%s: %s%s, a %.0f m da Hargrove e %.0f da Jason, %s", cosa, base.modello(h),
        if base.chiedi("PED::IS_PED_HUMAN", "h->b", h) == false then " (animale)" else "", if x then base.dist(x, y, H.x, H.y) else -1,
        if x then base.lontano_da(p, x, y) else -1, perche))
    return true
end

---------------------------------------------------------------- passanti

local function riga(t: string) -- in una strada piena non si riempie il log
    S.righe = (S.righe or 0) + 1
    if S.righe <= RIGHE then
        scrivi("passante: " .. t .. (if S.righe == RIGHE then " (degli altri non scrivo piu')" else ""))
    end
end
-- solo chi si legge per intero come un civile qualunque a piedi: nel dubbio non si tocca. Gli animali no: non ascoltano compiti da uomini
local function civile(h: string, p: string): boolean
    local c = base.chiedi
    if h == p or not base.esiste(h) then
        return false
    end
    local m = base.modello(h)
    if m == "?" or m == LUCIA or m == JASON or nostro(h) or K.nostro and K.nostro(h) or K.battuto and K.battuto(h) or K.gang and K.gang(h)
        or c("ENTITY::IS_ENTITY_DEAD", "h->b", h) ~= false or c("PED::IS_PED_HUMAN", "h->b", h) ~= true
        or c("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", h) ~= false or c("PED::_IS_PED_A_COP", "h->b", h) ~= false
        or c("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", h, false, false, false) ~= false or c("WEAPON::IS_PED_ARMED", "h,i32->b", h, 6) ~= false
        or c("PED::IS_PED_SHOOTING", "h->b", h) ~= false or c("PED::IS_PED_IN_COMBAT", "h,h->b", h, p) ~= false then
        return false
    end
    for i = 1, math.min(#(S.folla or {}), COPPIE) do
        local a = S.folla[i].h
        if a ~= h and c("PED::IS_PED_IN_COMBAT", "h,h->b", h, a) ~= false then
            return false
        end
    end
    return true
end
local function vaga(h: string)
    base.call("TASK::TASK_WANDER_STANDARD", "h,f32,i32->", h, 10.0, 0)
end
-- un punto a piedi dalla parte opposta di Hargrove: prima i marciapiedi, poi un terreno fuori dalle strade
local function lontano(v: any, h: string, H: any): (number?, number, number)
    local x, y, z = base.pos(h)
    if not x then
        return nil, 0, 0
    end
    local via = math.atan2(y - H.y, x - H.x)
    for _ = 1, 3 do -- quante ricerche per volta; la prossima riparte da qui
        if v.a >= 2 * #ANGOLI then
            break
        end
        local marciapiede, ang = v.a < #ANGOLI, via + math.rad(ANGOLI[v.a % #ANGOLI + 1])
        v.a += 1
        -- 12: niente interni, niente acqua, come per Hargrove
        local ok, si = base.call("PATH::GET_SAFE_COORD_FOR_PED", "v3,b,buf,i32->b", H.x + math.cos(ang) * META, H.y + math.sin(ang) * META, z, marciapiede, salvo, 12)
        if ok and si == true then
            local mx, my, mz = buffer.readf32(salvo, 0), buffer.readf32(salvo, 4), buffer.readf32(salvo, 8)
            local d = base.dist(mx, my, H.x, H.y)
            -- mai passando da Hargrove
            if d >= FUORI + 3 and d < 70 and math.abs(mz - z) < 5 and (mx - x) * (x - H.x) + (my - y) * (y - H.y) >= 0 and (marciapiede or not base.in_strada(mx, my, mz)) then
                return mx, my, mz
            end
        end
    end
    return nil, 0, 0
end
-- un passante alla volta, nei momenti in cui non si guarda se c'e' lotta
local function manda(p: string, H: any)
    if S.cosa == "lotta" or S.cosa == "forse" or not S.folla then
        return
    end
    for h, v in S.via do
        if v.vaga then -- e' arrivato: torna alla sua vita
            v.vaga = nil
            if civile(h, p) then
                vaga(h)
            end
            return
        end
    end
    for _, f in S.folla do
        local h = f.h
        local v = S.via[h]
        if S.ore >= (S.salta[h] or 0) and not (v and (v.basta or S.ore < v.fino)) then
            if not civile(h, p) then
                S.salta[h] = S.ore + 10
                return
            end
            if not v then
                v = { k = 0, a = 0, fino = 0, m = base.modello(h) }
                S.via[h] = v
            elseif v.k >= TENTATIVI then
                v.basta = true
                riga(string.format("%s non se ne va, e' a %.0f m: lo lascio stare", v.m, f.d))
                return
            end
            v.fatto = nil
            local mx, my, mz = nil, 0, 0
            if v.k < TENTATIVI - 1 then -- l'ultima volta l'altro compito: puo' darsi che uno dei due non lo ascolti
                mx, my, mz = lontano(v, h, H)
                if not mx and v.a < 2 * #ANGOLI then
                    return -- si continua a cercare la prossima volta
                end
            end
            v.k += 1
            v.fino = S.ore + ATTESA
            base.call("TASK::CLEAR_PED_TASKS", "h,b,b->", h, false, false) -- chi sta in uno scenario non si muove
            if mx then
                base.call("TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", h, mx, my, mz, 1.0, VUOTO, false, 0, -1.0)
            else
                vaga(h)
            end
            riga(string.format("%s a %.0f m da Hargrove, lo mando via (%d di %d, %s)", v.m, f.d, v.k, TENTATIVI, if mx then "verso un punto" else "a spasso"))
            return
        end
    end
end
-- fine di un giro: chi e' vicino e non se ne sta gia' andando, e com'e' finita con quelli mandati via. Nessuna chiamata al gioco
local function conta(G: any)
    S.via, S.salta = S.via or {}, S.salta or {}
    for h, v in S.via do
        local d = G.da[h]
        if v.fatto or v.basta then
            continue
        elseif not d then
            v.fatto = true
            riga(v.m .. " non c'e' piu'")
        elseif d >= FUORI then
            v.fatto, v.vaga, S.turno = true, d < RAGGIO, true
            riga(string.format("%s se n'e' andato, e' a %.0f m", v.m, d))
        end
    end
    local folla = {}
    for h in G.vicini do
        local prima = S.da and S.da[h]
        if prima and G.da[h] < prima + 0.7 then -- visto per la prima volta: forse e' solo di passaggio
            table.insert(folla, { h = h, d = G.da[h] })
        end
    end
    table.sort(folla, function(a, b)
        return a.d < b.d
    end)
    S.folla, S.da = folla, G.da
    S.turno = S.turno or #folla > 0
end

---------------------------------------------------------------- lotta

local function finisci(cosa: string?): string?
    if cosa == "lotta" or cosa == "forse" then
        S.folla = nil
    else
        conta(S.giro)
    end
    S.giro, S.cosa, S.letto = nil, cosa, true
    return cosa
end
-- fine di un giro durante la scena. f = il combattimento visto, { h, perche }
local function conferma(G: any, p: string, H: any): string?
    local f = G.forse
    if not f then
        if S.sospetto == "scritto" and S.cosa == "forse" then
            scrivi("lotta non confermata: la scena continua")
        end
        S.sospetto = nil
        return finisci(G.cosa)
    elseif S.sospetto then
        chi("lotta confermata", f[1], p, H, f[2])
        return finisci("lotta")
    end
    S.sospetto = if chi("lotta, prima lettura", f[1], p, H, f[2]) then "scritto" else "si"
    return finisci("forse")
end
-- nil, "lotta" o "armati"; durante la scena anche "forse". Un giro completo al secondo, o poco piu' se c'e' folla: al massimo PASSO persone per volta, e intanto vale l'ultima risposta.
-- Chi si e' visto si ricorda: l'elenco sono solo le persone vicine a Jason
function M.cosa(p: string, H: any, dt: number, scena: boolean?): string?
    if (scena == true) ~= (S.scena == true) then -- si guarda in un altro modo: da capo
        S.scena, S.giro, S.letto, S.cosa, S.folla, S.sospetto = scena == true, nil, nil, nil, nil, nil
    end
    S.t, S.ore = (S.t or 0) + dt, (S.ore or 0) + dt
    local G = S.giro
    if not G then
        if S.letto and (S.t < 1 or S.turno) then -- con la folla i giri si susseguono: tra uno e l'altro tocca comunque ai passanti
            S.turno = nil
            manda(p, H)
            return S.cosa
        end
        S.t = 0
        local visti: { [string]: boolean } = S.visti or {}
        S.visti = visti
        for _, h in base.vicini(p, "persona") or {} do
            visti[h] = true
        end
        G = { lista = {}, i = 0, qui = {}, suoi = {}, da = {}, vicini = {}, stretti = {}, forse = nil, cosa = nil }
        for h in visti do
            table.insert(G.lista, h)
        end
        S.giro = G
        if #G.lista > POCHE then -- leggere l'elenco costa gia' abbastanza: il resto alla prossima
            return S.cosa
        end
    elseif G.i >= #G.lista then -- si battono tra loro, o con i rinforzi di Jason?
        local primi = if scena then G.stretti else G.qui
        for a = 1, if G.forse then 0 else math.min(#primi, COPPIE) do
            for _, l in { G.qui, G.suoi } do
                for b = 1, math.min(#l, COPPIE) do
                    if l[b] ~= primi[a] and base.chiedi("PED::IS_PED_IN_COMBAT", "h,h->b", primi[a], l[b]) == true then
                        local perche = "si batte con " .. (if l == G.suoi then "un rinforzo" else "un altro, " .. base.modello(l[b]))
                        if not scena then
                            chi("lotta", primi[a], p, H, perche)
                            return finisci("lotta")
                        elseif not G.forse and base.chiedi("PED::IS_PED_HUMAN", "h->b", primi[a]) ~= false and base.chiedi("PED::IS_PED_HUMAN", "h->b", l[b]) ~= false then
                            G.forse = { primi[a], perche }
                        end
                    end
                end
            end
        end
        return if scena then conferma(G, p, H) else finisci(G.cosa)
    end
    for _ = 1, PASSO do
        G.i += 1
        local h = G.lista[G.i]
        if not h then
            break
        end
        local x, y, z = nil, 0, 0
        if h ~= p and base.esiste(h) then
            x, y, z = base.pos(h)
        end
        local da = if x then base.dist(x, y, H.x, H.y) else math.huge
        G.da[h] = if x then da else nil
        if da > RAGGIO or nostro(h) then
            S.visti[h] = nil
        elseif math.abs(z - H.z) > PIANO or base.chiedi("ENTITY::IS_ENTITY_DEAD", "h->b", h) == true then
            continue
        elseif K.nostro and K.nostro(h) then -- i rinforzi di Jason sono armati, ma stanno con lui
            table.insert(G.suoi, h)
        elseif not (K.battuto and K.battuto(h)) and base.chiedi("PED::_IS_PED_A_COP", "h->b", h) ~= true then
            table.insert(G.qui, h)
            local spara = base.chiedi("PED::IS_PED_SHOOTING", "h->b", h) == true
            local contro = (scena or not spara) and base.chiedi("PED::IS_PED_IN_COMBAT", "h,h->b", h, p) == true
            if (spara and (not scena or contro or da <= TRA_LORO)) or (contro and not scena) then
                chi("lotta", h, p, H, if spara then "spara" else "si batte con Jason")
                S.sospetto = if scena then "si" else nil
                return finisci("lotta")
            elseif contro then -- si finisce il giro: forse qualcuno spara
                G.forse = G.forse or { h, "si batte con Jason" }
            end
            if da <= TRA_LORO then
                table.insert(G.stretti, h)
            end
            local arma = if G.cosa then nil else armato(h, p)
            if arma then
                G.cosa = "armati"
                chi("armati", h, p, H, arma)
            elseif da <= VICINI and math.abs(z - H.z) <= STESSO then
                G.vicini[h] = true
            end
        end
    end
    if G.i >= #G.lista and #G.qui == 0 then
        return if scena then conferma(G, p, H) else finisci(nil)
    end
    return S.cosa
end
-- tra un tentativo di crearlo e l'altro: forse e' proprio un passante a tenere occupato il suo posto
function M.passanti(p: string, H: any, dt: number, da: number)
    if da <= LONTANO then
        M.cosa(p, H, dt)
    end
end
-- c'e' qualcuno, o la scena e' stata interrotta: si riparte dalla calma
function M.segna()
    S.visto, S.calmo, S.occhi = true, 0, 0
end
-- si sta aspettando
function M.attivo(): boolean
    return S.visto == true
end
-- qualcuno c'e' ancora, o e' finita da meno di CALMA secondi. Non conta il tempo in cui si aspetta che Jason guardi altrove
function M.disturbato(): boolean
    return S.visto == true and S.calmo < CALMA
end
-- qualcuno trattiene Hargrove da troppo: un uomo che non smette mai di battersi non deve fermare la storia
function M.troppo(): boolean
    return (S.tratt or 0) >= TRATTENUTO
end
-- true = non e' il momento di creare Hargrove. stelle = Jason e' ricercato; alto = su un tetto: a non comparirgli davanti pensa assalto_intro
function M.aspetta(p: string, dt: number, H: any, da: number, stelle: boolean, alto: boolean?): boolean
    if S.x and base.dist(S.x, S.y, H.x, H.y) > 10 then -- un altro posto
        S = {}
    end
    S.x, S.y = H.x, H.y
    local cosa = if stelle then "stelle" else M.cosa(p, H, dt)
    if cosa == "armati" then
        S.ev = (S.ev or 0) + dt
        if S.ev > ARMATI then
            if not S.basta then
                S.basta = true
                scrivi("restano li' e non si battono: non aspetto piu'")
            end
            cosa = nil
        end
    end
    if not stelle and da <= LI and cosa then -- i CALMA secondi dopo non contano: nessuno lo trattiene piu'
        S.tratt = (S.tratt or 0) + dt
    end
    if cosa then
        if not S.visto then
            scrivi(string.format("%s al posto dell'incontro, Jason a %.0f m: Hargrove aspetta", cosa, da))
        end
        M.segna()
        if cosa ~= "stelle" and da <= LI then
            K.obiettivo("quiete_no") -- una volta sola per incontro, anche ricaricando
        end
        return true
    elseif not S.visto then
        return not S.letto -- il primo giro non e' finito
    end
    S.calmo += dt
    if S.calmo < CALMA then
        return true
    elseif not alto and da < LONTANO and in_vista(p, H) then
        S.occhi += dt
        if S.occhi < OCCHI then
            return true
        end
    end
    scrivi("di nuovo calmo")
    S.visto = nil
    return false
end
function M.lontano() -- Jason se n'e' andato: la prossima volta si guarda da capo
    S = {}
end
function M.inizia(k: any, b: any, suo: any, vista: any)
    K, base, nostro, in_vista = k, b, suo, vista
end

return M
