-- L'incontro con Hargrove e la Montagne: crea, veste, monta e toglie; posa, dialogo, scelta e reazioni.
-- Quando si puo' e cosa succede dopo lo decide assalto_intro.luau. Tutto quello che c'e' qui e' stato provato in gioco (24/12)
-- con una sonda: ordine, attese e numeri vengono da li'.
local GameUI = require("game_ui")
local Prompt = require("prompt_helpers")
local NpcDirector = require("npc_director")
local okB, Brindisi = pcall(require, "assalto_brindisi") -- la birra dell'incontro da Comandante; senza, il resto funziona uguale
Brindisi = if okB then Brindisi else nil

local M: any = {}
local Nativi = require("assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'
local K: any = nil -- log, T, avviso, voce (facoltativa)

local MONTAGNE = "0xAB8A9425D879B1C4" -- vise-validate: model-hash
local STANIER = "0xBF0A70C52349C98F" -- vise-validate: model-hash (la stessa di taxi e polizia)
local HARGROVE = "0x37E46824DE0001A9" -- vise-validate: model-hash (a_m_m_aa_corporate_formal_mixed_high_00)
M.MODELLO = MONTAGNE

-- punti scelti dall'utente. z di Hargrove = la persona, non il suolo
M.P_MONTAGNE = { x = -2382.97, y = 505.01, z = 3.12, dir = math.rad(28.3) }
M.P_HARGROVE = { x = 187.742, y = -468.926, z = 20.871, dir = 0.2654 } -- Port Vice City, parcheggio in alto (27/12). Guarda a nord, verso la citta'
M.P_STANIER = { x = 194.42, y = -469.91, z = 20.51, dir = math.rad(163.8) } -- 7 metri a est di Hargrove. z = terreno (19.85) + SOPRA
M.RESTA = true -- il primo incontro: dopo aver parlato sale sulla Stanier e resta li', fermo; da un parcheggio in alto non lo si manda via a piedi
local PARLA = 4 -- metri, a piedi: comincia a parlare ancora di spalle
-- metri da Jason. La scena nasce entro DA, si ricomincia da capo oltre ESCE e si toglie oltre VIA: tra uno e l'altro c'e' spazio, cosi' non va e viene.
-- Fin qui a CERTO il terreno e' sempre stato caricato; piu' lontano si crea solo dove si legge (assalto_intro.luau). Sul tetto valgono CERTO, + 30 e LUNGO
M.DA, M.ESCE, M.VIA, M.CERTO = 250, 280, 330, 120
local LUNGO = 200
local SGELA = 100 -- metri: da qui auto e persona non sono mai tenute ferme
function M.fuori(alto: boolean?): number
    return if alto then M.CERTO + 30 else M.ESCE
end

-- braccia conserte 1-3, poi di guardia; se il gioco non ne tiene una si passa alla successiva
local POSE = { 0x03F4C5C7, 0x240964F6, 0xD80F2705, 0xAD5C9085 }
-- appoggiato all'auto: la prima e' quella provata in gioco e accettata (23 e 24/12); se nessuna tiene, in piedi a braccia conserte
-- la prima gli mette in mano una birra del gioco (scelta il 27/12); con le altre la sua bottiglia sta a terra
local BEVE = 0xC18DCFB7
local APPOGGIATO = { BEVE, 0x0C7F9D6F, 0x3039478F, 0x3A3DEBC6 }
local POSA_CMD = "0xEDD6EAB0ADB4ABC9" -- TASK::TASK_START_SCENARIO_IN_PLACE_HASH

-- Stanier: approvata grigia, con faro e ruote nere della polizia e nessuna vernice montata. L'ordine delle versioni e' quello
-- provato: non si sa se saltare quelle della polizia dia lo stesso aspetto
local CIVILE = 0x463FFAD6
local VERSIONI = { 0x8BDE041C, 0x2CA274DE, 0x7F8AE636 }
local TIENI = { 0x454727A6, 0xAD78E3E0, 0x71B8A62B, 0x138A13F1, 0x7491B3A0, 0x7F8F4E97 } -- faro, poi cerchi e ruote
-- posti della vernice: devono restare vuoti
local VERNICE = { 0xFDB508CB, 0x96853611, 0x45080836, 0x1B060A0C, 0x6111A819, 0x0EE0D415, 0xAF7C31EC, 0x6B7CD98D, 0xFCC27E2B, 0xE2A9482F, 0xCA4430C4 }
-- livrea 1 e 2, barra luminosa, sirene, luci sul tetto, numeri, insegna, pubblicita', paraurti a barre, localizzatore
local SEGNI = { 0x805D8F10, 0x46268FEE, 0x3DF45510, 0x290F4879, 0x89FF4ACF, 0x6BB95519, 0x253270AB, 0x2F888063, 0x0DE015EA, 0x578DE5E6,
    0xC120C701, 0xC6475E18, 0xD71712C2, 0x7057084C, 0x8C570222 }
local FARI = 0xC6A2C4F2 -- il gruppo di luci che SET_VEHICLE_LIGHTS accende

--, "words"
local PEZZI_TESTO = [[
    07A3F7C0 FA62E35F 66579EB2 3BB5C845 8C8BC67F A47C7007 9DBF0777 80A306CF 785D7AF9 78A686BB B5B05FD4 19E54102
    2A99048E BCF151CD 674D1AA8 89F88AB3 5ECF4C3F 1771567A 13DFA405 4B52FC69 09AD1256 2798DA69 05F50F71 56544852
    5AA7D621 0D98ACEA DD737041 74151025 5131CA5F 866734BD D68406E6 B569536A F7620C8F 97452B3F ABF94A71 E490523B
    D8BC0D9D F80F7138 14FCDDF8 61251445 E354E298 C2F454E7 FB34BC59 9B0D2C20 951D9C0C 3D6B5B2B DE6C6DB6 83F17461
    19F49B7B 876F6D18 C7962957 86DC1A2A 0D4B6F95 547568B0 8F6C99F0 A86B1720 B0CE883C CF38E03F 3A5E7F0C F1CF0D89
    D238666F 42F9FBFD 683F9392 FDC9D78A 39C92275 F8273C61 FDDE2F44 670F8D4C 4B253772 9F3E274A 5DBE22D4 6C057E4F
    99F16C5D 951693A5 C387ADFC 1B246F88 E07E9B46 E7250C34 54DC9077 E3CE7611 119237E7 2EA443FE EBCA8308 F5AD699F
    6EA87D37 D2F9D6BD F20D3E14 172CC303 F95B2EB3 AACCE8A4 68BC3B8F 70BA620A 0EAC3BE5 0180C1FB 9F2C2BE3 DC4AC3FF
    00D34C67 F3228B66 6F2FDC35 73070847 2B2C47F5 477493A9 E04DB9F2 1A0723F2 B2BFA7A8 232BE68A 362A596F 42E8C7CB
    2DC3FA22 6F1AAE6E B80E7467 FE3053E0 FA130BAF 65A09C50 412F5FD1 B46A82A2 20D4DD0A A543027C 8178A2B9 81C0C69B
    07DCE204 32303747 E54FCD92 754630E6 E36F64ED 9E341358 F5A93B31 8436FB70 E0BAC66B BB4905E6 752077DC FE2C6D59
    F36E3644 630AF3E6 E30E74A6 BE3360F2 F198F6C7 D063CED8 F805CC9D 5F4312F0 502B23B2 717F85BA BDE8EC6F 23FE509B
    6F6A13C6 1BE8BBA4 1E3E70D2 EB30AAFB EE04746F 34D0CA11 B5F23245 E5F0CDEF F61E7BB8 D892273A BCAE8FE5 CD483452
    6CD224D5 16F1EE64
]]
local BARRA, POSTO_BARRA = 0x34D0CA11, 0x253270AB -- la barra luminosa e il suo posto nell'auto salvata
local PEZZI: { number } = {}
local VOLUTO: { [number]: boolean } = {}
for s in string.gmatch(PEZZI_TESTO, "%x+") do
    local k = tonumber(s, 16) :: number
    VOLUTO[k] = true
    if k ~= BARRA then
        table.insert(PEZZI, k)
    end
end
table.insert(PEZZI, BARRA) -- per ultima: niente la deve sostituire dopo

local ASPETTO = "outfit_28" -- il suo aspetto nel modello, riconosciuto da questi sei capi
local CAPI = { 0x000E4270, 0x1E30A532, 0x5F48C201, 0x8C104169, 0xD078890E, 0xDE2ED81E }

---------------------------------------------------------------- base

local Veicoli = require("assalto_veicoli") -- ritrova quello che si chiede al gioco

local VUOTO = string.rep("\0", 16)
local function scrivi(t: string)
    K.log("intro: " .. t)
end
local function esa(k: number): string
    return string.format("%08X", k)
end
local function call(name: string, sig: string, ...): (boolean, any, any, any)
    if K and K.annuncia then
        K.annuncia("intro", name)
    end
    return Nativi.prova(name, sig, ...)
end
-- true, false, oppure nil se non si legge
local function chiedi(name: string, sig: string, ...): boolean?
    local ok, r = call(name, sig, ...)
    if ok and type(r) == "boolean" then
        return r
    end
    return nil
end
local function numero(name: string, sig: string, ...): number?
    local ok, r = call(name, sig, ...)
    return if ok and type(r) == "number" and r == r then r else nil
end
local function valido(h: any): boolean
    return type(h) == "string" and h ~= VUOTO and vise.native.handle_valid(h)
end
local function esiste(h: any): boolean
    return valido(h) and chiedi("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true
end
local function me(): string?
    local ok, p = call("PLAYER::PLAYER_PED_ID", "->h")
    return if ok and valido(p) then p else nil
end
local function pos(h: string): (number?, number, number)
    local ok, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
    if ok and type(x) == "number" then
        return x, y, z
    end
    return nil, 0, 0
end
local function dist(x1: number, y1: number, x2: number, y2: number): number
    return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end
local function lontano_da(h: string, x: number, y: number): number
    local a, b = pos(h)
    return if a then dist(a, b, x, y) else math.huge
end
-- modello come "0x" e 16 cifre maiuscole, "?" se non si legge
local function modello(h: string): string
    local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
    if not ok or m == nil then
        return "?"
    end
    local s = string.upper((string.gsub(tostring(m), "^0[xX]", "")))
    return "0x" .. string.rep("0", 16 - #s) .. s
end
local function in_auto(p: string): boolean?
    return chiedi("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false)
end
-- metri di altezza tra Jason e quella quota; non letta = lontano
M.CADUTO = 1.0 -- metri di differenza dalla sua quota: e' sprofondato o caduto, e forse non si vede
M.PIANO, M.SOTTO = 2.5, 12 -- oltre il primo non e' sullo stesso piano, oltre il secondo da li' non si vede il tetto
function M.dislivello(h: string, z: number): number
    local x, _, hz = pos(h)
    return if x then math.abs(hz - z) else math.huge
end
-- il primo incontro e' in un parcheggio a piu' piani: un'auto al piano di sotto, o ferma nello stallo accanto, non occupa il posto della Stanier
local function non_occupa(altro: any, q: any, h: string): boolean
    if q.nome ~= "Stanier" or (altro and altro.battute) then
        return false
    end
    local x, y, z = pos(h)
    return x ~= nil and (math.abs(z - q.z) > 2 or math.abs((x - q.x) * math.cos(q.dir) + (y - q.y) * math.sin(q.dir)) >= 2.3)
end
M.base = { vicini = Veicoli.vicini, call = call, chiedi = chiedi, numero = numero, valido = valido, esiste = esiste, me = me, pos = pos, dist = dist, lontano_da = lontano_da, modello = modello }

---------------------------------------------------------------- quello che abbiamo creato

-- { h, tipo, nome, modello, x, y, z, guidata, prove, attesa, rimandata }
local nostri: { any } = {}
local da_togliere: { any } = {}
local lavoro: any = nil -- la creazione in corso: una sola alla volta
local tinta: any = nil -- la Stanier che prende i suoi pezzi, mentre arriva Hargrove: { m, n }
local orologio = 0
local modelli: { [string]: boolean } = {} -- chiesti da noi
local cast: any = nil
local scena: any = nil -- la Stanier ferma: { n, giro }
local uscita: any = nil -- Hargrove che se ne va
local casa: any = nil -- i punti del primo incontro, mentre ne valgono altri
function M.punti(altro: any)
    casa = casa or { M.P_HARGROVE, M.P_STANIER }
    M.P_HARGROVE, M.P_STANIER = if altro then altro.hargrove else casa[1], if altro then altro.stanier or casa[2] else casa[2]
    if not altro then
        casa = nil
    end
end
local POSA: any = {}
local S: any = nil -- l'incontro: { fase, t, h (Hargrove), lista, i, dopo, riga_t, mare, esci, sub, pr, menu, da }
local esito: string? = nil -- per assalto_intro: accettato, rifiutato, lontano, colpo, perso

local function modello_pronto(m: string): boolean
    if not modelli[m] then
        modelli[m] = true
        call("STREAMING::REQUEST_MODEL", "u64->", m)
    end
    return chiedi("STREAMING::HAS_MODEL_LOADED", "u64->b", m) == true
end
-- un modello si lascia solo quando nessuna ricerca lo usa piu'
local function lascia_modelli()
    if lavoro then
        return
    end
    for m in table.clone(modelli) do
        local serve = false
        serve = Veicoli.recente("intro", m)
        if not serve then
            modelli[m] = nil
            call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", m)
        end
    end
end

local function e_nostro(h: string): boolean
    for _, l in { nostri, da_togliere } do
        for _, n in l do
            if n.h == h then
                return true
            end
        end
    end
    return false
end
local function persone_li(m: string, x: number, y: number, z: number, raggio: number): { string }
    local l: { string } = {}
    for _, c in Veicoli.lista({ tipo = "persona", modello = m, x = x, y = y, z = z }, raggio, me()) or {} do
        if not e_nostro(c.h) then
            table.insert(l, c.h)
        end
    end
    return l
end
-- vuota solo se si legge davvero che non c'e' nessuno
local function auto_vuota(h: string): boolean
    for posto = -1, 14 do
        local ok, g = call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", h, posto)
        if not ok or esiste(g) then
            return false
        end
    end
    return true
end
local function giocatore_su(h: string): boolean
    local p = me()
    if not p then
        return true -- nel dubbio non si tocca
    end
    local ok, v = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", p, false)
    if ok and v == h then
        return true
    end
    return chiedi("PED::IS_PED_IN_VEHICLE", "h,h,b,b,b->b", p, h, false, false, false) ~= false
end
-- guidata = ci sei salito, oppure non e' piu' dove l'abbiamo messa. Da li' in poi non si cancella piu'
local function guarda_guidata(n: any): boolean
    if n.tipo == "auto" and not n.guidata and (giocatore_su(n.h) or lontano_da(n.h, n.x, n.y) > 5) then
        n.guidata = true
        scrivi(n.nome .. ": usata o spostata, da adesso non la cancello piu'")
    end
    return n.guidata
end
-- FARE.terra e chi tiene ferma l'auto: metri dal terreno al centro della Stanier (vista in gioco: 2.58 su 1.92)
M.SOPRA = 0.66
local terra_z, terra_n = buffer.create(16), buffer.create(16)
local function sul_tetto(): boolean
    local a = if lavoro then lavoro.altro else nil
    return (a ~= nil and a.alto == true) or (S ~= nil and S.alto == true)
end
-- Jason e' lontano e il terreno sotto n non risulta caricato: resta ferma, se no cadrebbe. Da SGELA in poi, o col terreno, e' libera come sempre
local function tieni(n: any, p: string)
    local da = lontano_da(p, n.x, n.y)
    if da == math.huge or n.nome == "Montagne" or ((n.guidata or uscita ~= nil) and not n.gelo) or sul_tetto() then
        return
    end
    local ferma = da > SGELA and chiedi("ENTITY::HAS_COLLISION_LOADED_AROUND_ENTITY", "h->b", n.h) ~= true
    if ferma == (n.gelo == true) then
        return
    end
    n.gelo = if ferma then true else nil
    if ferma then
        call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", n.h, true)
        local _, _, ora = pos(n.h)
        if n.tipo == "auto" and ora and ora > n.z + 0.3 then -- appena nata, mezzo metro piu' su: si appoggia adesso
            local ok, si = call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "v3,buf,buf->b", n.x, n.y, n.z + 1.5, terra_z, terra_n)
            local z = if ok and si == true then buffer.readf32(terra_z, 0) + M.SOPRA else ora -- non si legge: resta dov'e'
            call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", n.h, n.x, n.y, if math.abs(z - n.z) <= 1.5 then z else ora, true, true, false, -1.0)
        end
        scrivi(string.format("%s: terreno non caricato, resta ferma. Jason a %.0f m", n.nome, da))
    elseif not (POSA.ora and POSA.ora.n == n and POSA.ora.bloccata) then
        call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", n.h, false)
    end
end
-- il motore riparte di nuovo da solo per chi ci sale: sempre, prima di lasciarla al gioco o a Jason
local function riaccendibile(n: any)
    if n.spenta then
        n.spenta = nil
        call("VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", n.h, false, true, false)
    end
end
local function lascia(n: any)
    if esiste(n.h) then
        riaccendibile(n)
        if n.gelo then
            n.gelo = nil
            call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", n.h, false)
        end
        call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(n.h))
    end
end
local function ancora_sua(n: any): boolean -- il riferimento potrebbe essere passato ad altro
    return esiste(n.h) and modello(n.h) == n.modello and n.h ~= me()
end
-- L'auto arriva dalla coda del gioco e non risulta di questo script: DELETE_VEHICLE allora azzera il riferimento e non toglie niente.
-- _DELETE_ENTITY_DEFERRED sulle auto non ha mai funzionato (36 prove in gioco). Qui la si prende in tre modi, dal piu' semplice
local function di_questo_script(h: string): boolean?
    return chiedi("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT", "h->b", h)
end
local function prendi(h: string): string
    local function proteggi(si: boolean)
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, si, true)
    end
    proteggi(true)
    if di_questo_script(h) then
        return "si', subito"
    end
    proteggi(false)
    if di_questo_script(h) then
        return "si', senza ospite"
    end
    proteggi(true)
    if di_questo_script(h) then
        return "si', tolta e rimessa la protezione"
    end
    call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(h))
    proteggi(true)
    return if di_questo_script(h) then "si', lasciata e ripresa" else "no"
end
local function cancella(n: any)
    if n.tipo == "auto" then
        prendi(n.h)
        -- su un'auto non protetta DELETE_VEHICLE puo' chiudere il gioco (VISE)
        if chiedi("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", n.h) == true then
            call("VEHICLE::DELETE_VEHICLE", "buf->", buffer.fromstring(n.h))
            if esiste(n.h) then -- come fa Kerosene
                call("ENTITY::DELETE_ENTITY", "buf->", buffer.fromstring(n.h))
            end
        end
        return
    end
    call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", n.h, true, true)
    local b = buffer.fromstring(n.h)
    call("PED::DELETE_PED", "buf->", b)
    if buffer.tostring(b) ~= VUOTO then
        call("ENTITY::_DELETE_ENTITY_DEFERRED", "h->", n.h)
    end
end
-- prima le persone, poi le auto. Un'auto con qualcuno dentro non si cancella mai
local function togli_passo(dt: number)
    if #da_togliere == 0 then
        return
    end
    local restano: { any }, persone = {}, false
    for _, n in da_togliere do
        persone = persone or (n.tipo == "persona" and not n.rimandata and ancora_sua(n))
    end
    for _, n in da_togliere do
        if not ancora_sua(n) then
            continue
        end
        if n.tipo == "auto" and guarda_guidata(n) then
            lascia(n)
            continue
        end
        if n.tipo == "auto" and persone then
            table.insert(restano, n)
            continue
        end
        n.prove += dt
        n.attesa = (n.attesa or 0) - dt
        if n.attesa <= 0 then
            n.attesa = if n.rimandata then 5 else 0.25
            if n.tipo ~= "auto" or auto_vuota(n.h) then
                cancella(n)
            end
        end
        if n.prove < 3 then
            table.insert(restano, n)
        elseif n.tipo == "auto" then
            -- visto in gioco: insistere non serve. Si lascia, e la prossima scena usa quella
            scrivi(n.nome .. ": non se ne va, la lascio al gioco")
            call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", n.h, false, true)
            lascia(n)
        else
            if not n.rimandata then
                n.rimandata = true
                scrivi(n.nome .. ": non se ne va, riprovo ogni 5 secondi")
            end
            table.insert(restano, n)
        end
    end
    da_togliere = restano
end
-- le auto guidate si lasciano al gioco, il resto si toglie
local function sgombera()
    for _, n in nostri do
        if ancora_sua(n) and guarda_guidata(n) then
            lascia(n)
        else
            table.insert(da_togliere, n)
        end
    end
    nostri = {}
end
local function registra(L: any, q: any, h: string)
    L.chiesto = nil
    q.h = h
    local n = { h = h, tipo = q.tipo, nome = q.nome, modello = q.modello, x = q.x, y = q.y, z = q.z, guidata = false, prove = 0, nata = orologio }
    table.insert(nostri, n)
    table.insert(L.fatti, n)
    if q.tipo == "auto" then
        prendi(h)
    else
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
    end
    local p = me()
    if p then
        tieni(n, p)
    end
end
-- la nostra persona o auto con quel nome
function M.di(nome: string): any
    for _, n in nostri do
        if n.nome == nome and ancora_sua(n) then
            return n
        end
    end
    return nil
end

---------------------------------------------------------------- pezzi delle auto

local pezzi_out = buffer.create(32)
-- i pezzi che il gioco elenca sull'auto; nil se non si legge
local function leggi_pezzi(h: string): { number }?
    buffer.fill(pezzi_out, 0, 0)
    if not call("VEHICLE::_GET_MOD_ITEMS_ON_VEHICLE", "h,buf->", h, pezzi_out) then
        return nil
    end
    local addr = buffer.readu32(pezzi_out, 4) * 4294967296 + buffer.readu32(pezzi_out, 0)
    local testa = if addr >= 65536 then vise.memory.read(addr, 40) else nil
    if testa == nil then
        return nil
    end
    local n, passo = buffer.readu32(testa, 8), buffer.readu32(testa, 16)
    if n == 0 or n > 500 or (passo ~= 4 and passo ~= 8) then
        return nil
    end
    local mem = vise.memory.read(addr + 40, n * passo)
    if mem == nil then
        return nil
    end
    local l: { number } = {}
    for i = 0, n - 1 do
        local k = buffer.readu32(mem, i * passo)
        if k ~= 0 then
            table.insert(l, k)
        end
    end
    return l
end
local function buono(k: number?): number?
    return if k and k ~= 0 and k ~= -1 and k ~= 0xFFFFFFFF then k % 4294967296 else nil
end
local function posto_di(k: number): number?
    return buono(numero("VEHICLE::_GET_VEHICLE_MOD_ITEM_SLOT", "u32->u32", k))
end
local function nel_posto(h: string, posto: number): number?
    return buono(numero("VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE", "h,u32->u32", h, posto))
end
local function metti_pezzo(h: string, k: number)
    local ok, err = call("VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32,b->", h, k, false)
    if not ok then
        scrivi("pezzo " .. esa(k) .. " rifiutato: " .. tostring(err))
    end
end
local function togli_pezzo(h: string, k: number)
    local ok, err = call("VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE", "h,u32->", h, k)
    if not ok then
        scrivi("pezzo " .. esa(k) .. " non tolto: " .. tostring(err))
    end
end

-- e' una Montagne montata da noi? La barra luminosa, e un pezzo ogni 13 dei nostri 158 (se ne perdona uno). Solo lettura
function M.nostra(h: string): boolean
    local function c_e(k: number): boolean
        if chiedi("VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE", "h,u32->b", h, k) == true then
            return true
        end
        local posto = posto_di(k)
        return posto ~= nil and nel_posto(h, posto) == k
    end
    if modello(h) ~= MONTAGNE or not c_e(BARRA) then
        return false
    end
    local mancano = 0
    for i = 1, #PEZZI - 1, 13 do
        mancano += if c_e(PEZZI[i]) then 0 else 1
    end
    return mancano <= 1
end

-- Ordine: prima si aggiunge (un pezzo nuovo prende il posto di quello che c'e'), poi si riprova liberando il posto, e solo
-- alla fine si tolgono gli estranei. Cosi' un pezzo rifiutato non lascia mai un buco nell'auto.
local PASSI: { [string]: (any, string, number) -> () } = {}
local function vai(m: any, fase: string)
    m.fase, m.i, m.t = fase, 0, 0
end
-- i prossimi `quanti` di una lista; true quando e' finita
local function alcuni(m: any, l: { any }, quanti: number, f: (any) -> ()): boolean
    for _ = 1, quanti do
        if m.i >= #l then
            break
        end
        m.i += 1
        f(l[m.i])
    end
    return m.i >= #l
end
local function rileggi(m: any, h: string)
    m.lista = leggi_pezzi(h)
    m.su = {}
    for _, k in m.lista or {} do
        m.su[k] = true
    end
end
local function montato(m: any, h: string, k: number): boolean
    return m.su[k] == true or chiedi("VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE", "h,u32->b", h, k) == true
end

function PASSI.posti(m, _h, _dt)
    if alcuni(m, PEZZI, 8, function(k)
        m.posto[k] = posto_di(k)
    end) then
        local b = m.posto[BARRA]
        m.posto[BARRA] = b or POSTO_BARRA
        vai(m, "leggi")
    end
end
function PASSI.leggi(m, h, _dt)
    rileggi(m, h)
    if not m.lista and m.t < 3 then
        return
    end
    m.mancano = {}
    for _, k in PEZZI do
        if not m.su[k] then
            table.insert(m.mancano, k)
        end
    end
    vai(m, "monta")
end
function PASSI.monta(m, h, _dt)
    if alcuni(m, m.mancano, 4, function(k)
        local posto = m.posto[k]
        if posto and (m.giro == 2 or k == BARRA) then
            local c = nel_posto(h, posto)
            if c and not VOLUTO[c] then
                togli_pezzo(h, c)
                m.tolti[posto] = c
            end
        end
        metti_pezzo(h, k)
    end) then
        vai(m, "attesa")
    end
end
function PASSI.attesa(m, h, _dt)
    if m.t >= 1 then
        rileggi(m, h)
        m.ancora = {}
        vai(m, "controlla")
    end
end
function PASSI.controlla(m, h, _dt)
    if alcuni(m, m.mancano, 8, function(k)
        if not montato(m, h, k) then
            table.insert(m.ancora, k)
        end
    end) then
        m.mancano = m.ancora
        if m.giro == 1 and #m.mancano > 0 then
            m.giro = 2
            vai(m, "monta")
            return
        end
        m.vuoti = {} -- posti che non hanno avuto il pezzo voluto: li' resta quello di serie
        for _, k in m.mancano do
            local posto = m.posto[k]
            if posto then
                m.vuoti[posto] = true
                if m.tolti[posto] then
                    metti_pezzo(h, m.tolti[posto])
                end
            end
        end
        m.estranei = {}
        for _, k in m.lista or {} do
            if not VOLUTO[k] then
                table.insert(m.estranei, k)
            end
        end
        vai(m, "pulisci")
    end
end
function PASSI.pulisci(m, h, _dt)
    if alcuni(m, m.estranei, 4, function(k)
        local posto = posto_di(k)
        if posto and not m.vuoti[posto] then
            togli_pezzo(h, k)
        end
    end) then
        vai(m, "attesa2")
    end
end
function PASSI.attesa2(m, h, _dt)
    if m.t >= 1 then
        rileggi(m, h)
        m.no = {}
        vai(m, "finale")
    end
end
function PASSI.finale(m, h, _dt)
    if alcuni(m, PEZZI, 8, function(k)
        if not montato(m, h, k) then
            table.insert(m.no, esa(k))
        end
    end) then
        scrivi(string.format("Montagne: %d pezzi su %d%s", #PEZZI - #m.no, #PEZZI, if #m.no > 0 then ", mancano " .. table.concat(m.no, " ", 1, math.min(#m.no, 8)) else ""))
        m.fase = "fatto"
    end
end

local TINTA: { [string]: (any, string) -> () } = {}
local function firma(l: { number }?): string?
    return if l then table.concat(l, " ") else nil
end
-- la versione e' montata: dopo `tanto` secondi in ogni caso, prima solo se i pezzi sono cambiati e si leggono uguali due volte di fila
local function assestata(m: any, h: string, tanto: number): boolean
    if m.t >= tanto then
        return true
    elseif m.t < m.leggo then
        return false
    end
    m.leggo = m.t + 0.2
    local f, prima = firma(leggi_pezzi(h)), m.ora
    m.ora = f
    return f ~= nil and f == prima and f ~= m.era
end
function TINTA.versione(m, h) -- civile, le tre della polizia, di nuovo civile: di ognuna si guarda cosa ha montato
    if m.k > 0 and not assestata(m, h, 1) then
        return
    end
    local su = leggi_pezzi(h)
    m.era, m.ora, m.leggo = firma(su), nil, 0.3
    if m.k > 0 then
        for _, k in su or {} do
            if m.k == 1 then
                m.civili[k] = true
            elseif not m.civili[k] and not table.find(TIENI, k) then
                m.estranei[k] = true
            end
        end
    end
    m.k += 1
    call("VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH", "h,u32->", h, if m.k == 1 then CIVILE else VERSIONI[m.k - 1] or CIVILE)
    vai(m, if m.k > #VERSIONI + 1 then "segni" else "versione")
end
function TINTA.segni(m, h)
    if not assestata(m, h, 1.5) then
        return
    end
    for _, posto in SEGNI do
        local k = nel_posto(h, posto)
        if k then
            togli_pezzo(h, k)
        end
    end
    for _, k in leggi_pezzi(h) or {} do -- quello che la versione civile non ha tolto da sola
        if m.estranei[k] then
            togli_pezzo(h, k)
        end
    end
    m.volte = 1
    vai(m, "controlla")
    for _, k in TIENI do
        metti_pezzo(h, k)
    end
end
function TINTA.controlla(m, h)
    if m.t < 1 then
        return
    end
    local mancano: { string }, vernici: { string } = {}, {}
    for _, k in TIENI do
        -- il faro sta nel suo posto ma non risulta "installato": valgono tutte e due le letture
        local posto = posto_di(k)
        if chiedi("VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE", "h,u32->b", h, k) ~= true and not (posto and nel_posto(h, posto) == k) then
            table.insert(mancano, esa(k))
            metti_pezzo(h, k)
        end
    end
    for _, posto in VERNICE do
        local k = nel_posto(h, posto)
        if k then
            table.insert(vernici, esa(posto) .. "=" .. esa(k))
            togli_pezzo(h, k)
        end
    end
    m.volte += 1
    if (#mancano > 0 or #vernici > 0) and m.volte <= 4 then
        vai(m, "controlla")
        return
    end
    scrivi("Stanier: pezzi mancanti " .. (if #mancano > 0 then table.concat(mancano, " ") else "nessuno")
        .. ", vernici rimaste " .. (if #vernici > 0 then table.concat(vernici, " ") else "nessuna"))
    m.fase = "fatto"
end

---------------------------------------------------------------- vestiti di Hargrove

-- ogni raccolta presa al gioco si segna, cosi' si restituisce anche se ci si ferma a meta'
local raccolte: { [number]: boolean } = {}
local function nuova_raccolta(): number?
    local c = numero("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if c then
        raccolte[c] = true
    end
    return c
end
local function rendi_raccolte()
    for c in table.clone(raccolte) do
        raccolte[c] = nil
        call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", c)
    end
end
-- una raccolta con quello che la persona ha addosso. Mai chiamata sul giocatore
local function copia_di(h: string): number?
    local c = if h ~= me() then nuova_raccolta() else nil
    return if c and chiedi("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", h, c) then c else nil
end
-- legge fino a 20 capi per volta. true quando ha finito
local function leggi_raccolta(v: any, c: number): boolean
    for _ = 1, 20 do
        local ok, s = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", c, v.i)
        local cifre = if ok and s ~= nil then string.upper((string.gsub(tostring(s), "^0[xX]", ""))) else ""
        cifre = string.rep("0", 16 - #cifre) .. cifre
        local capo = tonumber(string.sub(cifre, 9), 16)
        if not capo or capo == 0 or v.i >= 300 then
            return true
        end
        v.addosso[capo] = true
        v.i += 1
    end
    return false
end
local richieste: { [string]: boolean } = {}
local function rendi_richieste()
    for h in table.clone(richieste) do
        richieste[h] = nil
        call("MISC::_RELEASE_OUTFIT_REQUEST", "h->", h)
    end
end
local VESTI: { [string]: (any, string) -> () } = {}
function VESTI.attesa(v, _h)
    if v.t >= (if v.volte then 1.5 else 0.5) then -- la prima volta subito: se non lo prende, VESTI.riconosci lo vede e si riprova
        vai(v, "chiedi")
    end
end
function VESTI.chiedi(v, _h)
    rendi_richieste()
    v.volte = (v.volte or 0) + 1
    if v.volte > 3 then
        scrivi("Hargrove: aspetto non messo, resta quello scelto dal gioco")
        v.fase = "fatto"
        return
    end
    local ok, r = call("VISE::_REQUEST_MODEL_OUTFIT", "u64,u32->h", HARGROVE, vise.joaat(ASPETTO))
    if ok and valido(r) then
        richieste[r] = true
        v.req = r
        vai(v, "indossa")
    else
        vai(v, "attesa")
    end
end
function VESTI.indossa(v, h)
    if chiedi("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", v.req) and h ~= me() then
        call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", h, v.req, false)
        vai(v, "copia")
    elseif v.t > 5 then
        vai(v, "chiedi")
    end
end
function VESTI.copia(v, h)
    if v.t >= 0.6 then
        rendi_raccolte()
        v.sua, v.addosso = copia_di(h), {}
        vai(v, "riconosci")
    end
end
function VESTI.riconosci(v, _h)
    if v.sua and not leggi_raccolta(v, v.sua) then
        return
    end
    for _, k in CAPI do
        if v.sua and not v.addosso[k] then
            vai(v, "chiedi")
            return
        end
    end
    v.fase = "fatto"
end

---------------------------------------------------------------- creazione, una cosa alla volta

-- fermata = non e' un guasto: Jason se ne va, o la scena si toglie
local function annulla(perche: string, scaduta: boolean?, fermata: boolean?)
    local L = lavoro
    if not L then
        return
    end
    lavoro = nil
    if L.da and L.da > M.CERTO and not fermata then -- da lontano una volta sola: poi si riprova da vicino, come sempre
        M.da_vicino = true
    end
    if L.chiesto then
        Veicoli.persa(L.chiesto.e, scaduta)
    end
    if cast then
        pcall(cast.cleanup, cast, "delete")
        cast = nil
    end
    rendi_raccolte()
    rendi_richieste()
    for _, n in L.fatti do
        local i = table.find(nostri, n)
        if i then
            table.remove(nostri, i)
            table.insert(da_togliere, n) -- se e' stata guidata, togli_passo la lascia
        end
    end
    scrivi(L.nome .. ": interrotto, " .. perche)
end
local function fase(L: any, f: string)
    L.fase, L.t, L.presso = f, 0, 0
end

local INGOMBRO = 7 -- metri
local FARE: { [string]: (any, any, string, number) -> () } = {}
function FARE.prossimo(L, _q, _p, _dt)
    L.i += 1
    local q = L.cose[L.i]
    fase(L, if not q then "fine" elseif q.tipo == "auto" then "modello" else "persona")
end
-- negli incontri di promozione la Stanier e' un di piu': se non si puo' mettere, la scena va avanti senza
local function rinuncia_auto(L: any, q: any, perche: string): boolean
    if not L.altro or q.nome ~= "Stanier" then
        return false
    elseif L.altro.cofano then -- senza l'auto non ci si appoggia: chi ha chiesto la scena aspetta e riprova
        M.occupata = perche
        annulla("niente Stanier, si riprova: " .. perche)
        return true
    end
    scrivi("scena senza la Stanier: " .. perche)
    fase(L, "prossimo")
    return true
end
function FARE.modello(L, q, _p, _dt)
    if modello_pronto(q.modello) then
        fase(L, "chiedi")
    elseif L.t > 15 then
        if not rinuncia_auto(L, q, "il modello non si carica") then
            annulla("il modello di " .. q.nome .. " non si carica")
        end
    end
end
-- Hargrove si appoggia all'auto: la quota si prende dal terreno letto li', appena e' caricato. Se non si legge, o e' lontano da quello scritto, vale quella scritta
-- La quota scritta mai con Jason lontano: li' si aspetta che il terreno si carichi
local SCARTO, CARICA, PAZIENZA = 1.5, 3, 60 -- metri; secondi con Jason vicino; secondi in tutto, con Jason lontano
function FARE.terra(L, q, _p, _dt)
    call("STREAMING::REQUEST_COLLISION_AT_COORD", "v3->", q.x, q.y, q.z)
    local ok, si = call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "v3,buf,buf->b", q.x, q.y, q.z + SCARTO, terra_z, terra_n)
    local z = if ok and si == true then buffer.readf32(terra_z, 0) else nil
    local d = if z then z + M.SOPRA - q.z else nil
    if d and math.abs(d) <= SCARTO then
        scrivi(string.format("Stanier: terreno %.2f, centro a %.2f (scritto %.2f)", z, q.z + d, q.z))
        q.z += d
        for _, c in L.cose do
            if c.nome == "Hargrove" then
                c.z += d
            end
        end
        -- copie: le tabelle dei posti restano quelle scritte
        M.P_STANIER, M.P_HARGROVE = table.clone(M.P_STANIER), table.clone(M.P_HARGROVE)
        M.P_STANIER.z, M.P_HARGROVE.z = q.z, M.P_HARGROVE.z + d
    elseif L.presso < CARICA then
        if L.t > PAZIENZA then
            annulla("terreno mai caricato")
        end
        return
    else
        scrivi(string.format("Stanier: terreno %s, uso la quota scritta, %.2f", if z then string.format("letto a %.2f, troppo lontano", z) else "non letto", q.z))
    end
    L.terra = true
    fase(L, "chiedi")
end
local function arrivata(L: any, q: any)
    if q.modello ~= MONTAGNE then -- i pezzi si montano mentre arriva Hargrove
        tinta = { m = { k = 0, civili = {}, estranei = {}, leggo = 0, fase = "versione", i = 0, t = 0 }, n = L.fatti[#L.fatti] }
        fase(L, "prossimo")
        return
    end
    L.m = { giro = 1, tolti = {}, posto = {}, su = {} }
    vai(L.m, "posti")
    fase(L, "pezzi")
end
-- una uguale, vuota e mai guidata, ferma quasi esattamente al suo posto: e' quella lasciata prima
local function sembra_nostra(q: any, h: string): boolean
    if not auto_vuota(h) or giocatore_su(h) or chiedi("ENTITY::IS_ENTITY_DEAD", "h->b", h) ~= false then
        return false
    end
    if q.modello == MONTAGNE and not M.nostra(h) then -- potrebbe essere di Jason: non si tocca
        return false
    end
    -- mai un'auto guidata da qualcuno: potrebbe essere quella di Jason, il taxi o la polizia
    local ok, u = call("VEHICLE::GET_LAST_PED_IN_VEHICLE_SEAT", "h,i32->h", h, -1)
    if not ok or esiste(u) then
        return false
    end
    local d = numero("ENTITY::GET_ENTITY_HEADING", "h->f32", h)
    return d ~= nil and lontano_da(h, q.x, q.y) < 1 and math.abs((math.deg(d - q.dir) + 180) % 360 - 180) < 10
end
-- un mezzo vuoto, fermo, non di Jason e non nostro? Quello che non si legge vale come un no
local function di_nessuno(p: string, h: string): boolean
    if e_nostro(h) or not auto_vuota(h) or giocatore_su(h) then
        return false
    end
    local v = numero("ENTITY::GET_ENTITY_SPEED", "h->f32", h)
    local ok, u = call("VEHICLE::GET_LAST_PED_IN_VEHICLE_SEAT", "h,i32->h", h, -1)
    return v ~= nil and v < 0.2 and ok and u ~= p
end
local accanto_detto = ""
function FARE.chiedi(L, q, p, _dt)
    local e = Veicoli.sospesa("intro", q.nome, q)
    if e and e.h and not e_nostro(e.h) and auto_vuota(e.h) then -- quella chiesta prima, ritrovata
        Veicoli.adottata(e)
        registra(L, q, e.h)
        scrivi(q.nome .. ": adottata quella creata prima")
        arrivata(L, q)
        return
    elseif e then
        annulla(q.nome .. " di prima non si e' ancora ritrovata")
        return
    end
    if L.altro and not L.sgombro then -- la gente prima: due ricerche nello stesso istante non si possono fare
        local gente = Veicoli.lista({ tipo = "persona", x = q.x, y = q.y, z = q.z }, 4, p)
        if gente and #gente == 0 then
            L.sgombro = true
        elseif gente or L.t > 5 then
            rinuncia_auto(L, q, "c'e' qualcuno al suo posto, o non si legge")
            return
        else
            return -- si riprova tra poco
        end
    end
    local stretto = if L.altro and L.altro.battute then INGOMBRO else 3 -- li' si arriva in macchina, e un camion e' lungo: basta che ci sia qualcosa attorno
    local intorno, riprova, certo = Veicoli.lista({ tipo = "auto", x = q.x, y = q.y, z = q.z }, if L.altro and L.altro.accanto then 10 else math.max(4.5, stretto), p) -- 10: un braccio lungo arriva da lontano
    if not intorno or (not certo and #intorno == 0) then -- un elenco pieno non dice che il posto e' libero
        if ((not intorno and not riprova) or L.t > 5) and not rinuncia_auto(L, q, "non vedo i veicoli attorno al posto") then
            annulla("non vedo i veicoli attorno al posto di " .. q.nome)
        end
        return
    elseif not Veicoli.raggiungibile(p, q.x, q.y) then
        if not rinuncia_auto(L, q, "da qui non si ritroverebbe") then
            annulla(q.nome .. ": da qui non si ritroverebbe, si crea da piu' vicino")
        end
        return
    end
    for _, c in intorno do
        if modello(c.h) == q.modello and sembra_nostra(q, c.h) then
            registra(L, q, c.h)
            scrivi(string.format("%s: riuso quella che c'e' (vista %s)", q.nome, c.fonte))
            arrivata(L, q)
            return
        end
    end
    local escluse, fermi = {}, {}
    if L.altro and L.altro.cofano then
        Brindisi.a_destra()
    end
    for _, c in intorno do
        if L.altro and L.altro.accanto and di_nessuno(p, c.h) then -- questi si misurano, qui sotto
            table.insert(fermi, { h = c.h, d = c.d, modello = modello(c.h) })
        elseif c.d < stretto and not non_occupa(L.altro, q, c.h) then
            if rinuncia_auto(L, q, string.format("c'e' un altro veicolo a %.1f m dal suo posto, modello %s", c.d, modello(c.h))) then
                return
            end
            M.occupato_da_altri = true
            annulla("il posto di " .. q.nome .. " e' occupato")
            return
        end
        escluse[c.h] = true
    end
    if #fermi > 0 then
        local no, visti = Brindisi.ingombro(q, q.modello, fermi)
        if visti ~= accanto_detto then
            accanto_detto = visti
            scrivi("accanto al posto: " .. visti)
        end
        if no then
            rinuncia_auto(L, q, "un mezzo tocca " .. no)
            return
        end
    end
    if L.altro and lontano_da(p, q.x, q.y) < 4 then
        rinuncia_auto(L, q, "c'e' Jason al suo posto")
        return
    end
    if L.altro and L.altro.cofano then -- nessuno sotto l'auto, nemmeno un corpo rimasto li'
        for _, h in Veicoli.vicini(p, "persona") or {} do
            if lontano_da(h, q.x, q.y) < 3 or lontano_da(h, M.P_HARGROVE.x, M.P_HARGROVE.y) < 1.5 then
                rinuncia_auto(L, q, "c'e' una persona, o un corpo, al suo posto")
                return
            end
        end
    end
    if L.altro and L.altro.cofano and not L.terra then -- il posto e' libero: prima la quota, poi si riguarda e si crea
        fase(L, "terra")
        return
    end
    call("STREAMING::REQUEST_COLLISION_AT_COORD", "v3->", q.x, q.y, q.z)
    local ok, r = call("VISE::_CREATE_VEHICLE", "u64,v3,f32->i32", q.modello, q.x, q.y, q.z + 0.5, q.dir)
    if ok and r == 1 then
        local mia = Veicoli.chiesta({ chi = "intro", tipo = "auto", nome = q.nome, modello = q.modello, x = q.x, y = q.y, z = q.z, escluse = escluse })
        L.chiesto = { q = q, e = mia }
        fase(L, "arriva")
    elseif not ok or r ~= 0 then
        annulla(q.nome .. " rifiutata dal gioco (" .. tostring(r) .. ")")
    elseif L.t > 10 then
        annulla("il gioco e' impegnato")
    end
end
function FARE.arriva(L, q, p, dt)
    L.cerca = (L.cerca or 0) - dt
    if L.cerca > 0 then
        return
    end
    L.cerca = 0.3
    local h = Veicoli.cerca(L.chiesto.e, 3, p)
    if h then
        registra(L, q, h)
        scrivi(string.format("%s creata dopo %.1f s", q.nome, L.t))
        arrivata(L, q)
    elseif L.presso > 10 then
        annulla(q.nome .. " non e' arrivata", true)
    elseif L.t > PAZIENZA then -- da lontano forse non si vede: resta tra quelle da ritrovare, e non se ne chiede un'altra
        annulla(q.nome .. " non si vede da lontano")
    end
end
function FARE.pezzi(L, q, _p, dt)
    if guarda_guidata(L.fatti[#L.fatti]) then -- Jason e' gia' salito: basta cosi', l'auto e' sua
        fase(L, "prossimo")
        return
    end
    L.m.t += dt
    PASSI[L.m.fase](L.m, q.h, dt)
    if L.m.fase == "fatto" then
        fase(L, "prossimo")
    end
end
function FARE.persona(L, q, _p, _dt)
    if cast == nil then
        cast = NpcDirector.Director.new({ auto_cleanup_on_unload = false } :: any)
    end
    if K.annuncia then
        K.annuncia("intro", "VISE::_CREATE_PED")
    end
    if Veicoli.sospesa("intro", q.nome, q) then -- mai due
        annulla(q.nome .. " di prima non si e' ancora ritrovato")
        return
    end
    local e = Veicoli.chiesta({ chi = "intro", tipo = "persona", nome = q.nome, modello = q.modello, x = q.x, y = q.y, z = q.z })
    local chiesto, primo = { q = q, escluse = e.escluse, e = e }, true
    L.chiesto, L.lungo = chiesto, L.da ~= nil and L.da > M.CERTO -- da lontano puo' darsi che si veda solo piu' tardi
    fase(L, "persona_arriva")
    cast:spawn_async({ model = q.modello, x = q.x, y = q.y, z = q.z, heading = q.dir, mission_entity = true, search_radius = 3,
        timeout_ms = if L.lungo then PAZIENZA * 1000 else 10000, behavior = "none", invincible = true, block_non_temp_events = true,
        async_candidates = function(x: number, y: number, _z: number, raggio: number): { string }
            local l = persone_li(q.modello, x, y, q.z, raggio)
            if primo then -- prima della richiesta: chi c'e' gia' non e' nostro
                primo = false
                for _, h in l do
                    chiesto.escluse[h] = true
                end
            end
            return l
        end } :: any, function(h: string?, err: string?)
        if h and cast then
            cast:untrack(h)
        end
        if h then
            Veicoli.arrivata(e)
        end
        if h and (lavoro ~= L or L.chiesto ~= chiesto) then
            table.insert(da_togliere, { h = h, tipo = "persona", nome = q.nome, modello = q.modello, x = q.x, y = q.y, z = q.z, guidata = false, prove = 0 })
        elseif h and h ~= me() then
            registra(L, q, h)
            call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, true)
            call("TASK::TASK_STAND_STILL", "h,i32->", h, -1)
        elseif lavoro == L then
            L.persa = tostring(err)
        end
    end)
end
function FARE.persona_arriva(L, q, _p, _dt)
    if L.persa then
        annulla(q.nome .. " non e' arrivato (" .. L.persa .. ")")
    elseif q.h then
        L.v = {}
        vai(L.v, "attesa")
        fase(L, "vestiti")
    elseif L.presso > (if L.lungo then 11 else 30) or L.t > PAZIENZA + 10 then
        annulla(q.nome .. " non e' arrivato")
    end
end
function FARE.vestiti(L, q, _p, dt)
    L.v.t += dt
    VESTI[L.v.fase](L.v, q.h)
    if L.v.fase == "fatto" then
        rendi_raccolte()
        rendi_richieste()
        fase(L, "prossimo")
    end
end
-- ferma, chiusa e spenta. Ogni mezzo secondo si rimette il freno e, se il gioco li ha riaccesi, si spengono motore e fari
-- mai = nemmeno chi ci siede dentro la riaccende da solo (visto in gioco il 27/12: Hargrove ci provava di continuo)
local function spegni(h: string, prima: boolean, mai: boolean?)
    call("VEHICLE::SET_VEHICLE_HANDBRAKE", "h,b->", h, true)
    if prima or chiedi("VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING", "h->b", h) == true then
        call("VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", h, false, true, mai == true)
    end
    if prima or chiedi("VEHICLE::_GET_LIGHTS_STATE", "h,u32->b", h, FARI) == true then
        call("VEHICLE::SET_VEHICLE_LIGHTS", "h,i32->", h, 1) -- 1 = spenti
    end
    if prima then
        call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", h, 2) -- 2 = chiusa
    end
end
function FARE.fine(L, _q, _p, _dt)
    if L.nome == "Montagne" then
        lavoro = nil
        return
    end
    local n = M.di("Stanier")
    if n and not guarda_guidata(n) then
        scena = { n = n }
        spegni(n.h, true)
    end
    fase(L, "posa")
end
function FARE.posa(L, _q, _p, _dt)
    if L.altro and L.altro.cofano and scena and L.t < 6 then -- l'auto si sta ancora assestando: il punto si calcola da ferma
        local _, _, z = pos(scena.n.h)
        local prima = L.auto_z
        L.auto_z, L.auto_t = z, L.auto_t or L.t
        -- nasce mezzo metro piu' su: se e' ancora li' il gioco non la muove, e si aspetta di piu'
        if orologio - scena.n.nata < (if z > scena.n.z + 0.3 then 2.5 else 0.7) then
            return
        elseif not prima or math.abs(z - prima) > 0.005 or L.t - L.auto_t < 0.5 then
            L.auto_t = if prima and math.abs(z - prima) <= 0.005 then L.auto_t else L.t
            return
        end
    end
    lavoro = nil
    local n = M.di("Hargrove")
    if n then
        call("TASK::TASK_STAND_STILL", "h,i32->", n.h, -1)
        S = { fase = "posa", t = 0, tempo = 0, h = n, da = math.huge, rifiutata = L.rifiutata,
            battute = if L.altro then L.altro.battute else nil, alto = if L.altro then L.altro.alto else nil,
            resta = if L.altro then L.altro.alto or L.altro.resta else M.RESTA, inizio = L.inizio }
        S.davanti = if L.altro then L.altro.davanti else nil
        local H = if L.altro and L.altro.cofano and scena and Brindisi then Brindisi.appoggio_vero(scena.n.h) else nil
        if H then -- conta dove si e' fermata davvero l'auto
            M.P_HARGROVE = H
            S.cofano = true
            Brindisi.comincia(scena.n.h)
        end
        POSA.comincia(n)
    else
        sgombera()
    end
end
local function lavoro_passo(p: string, dt: number)
    if cast then
        cast:tick(dt)
    end
    local L = lavoro
    if not L then
        return
    end
    L.t += dt
    L.guardo = (L.guardo or 0) - dt
    if L.nome ~= "Montagne" and L.guardo <= 0 then
        L.guardo = 0.25
        local da = math.min(lontano_da(p, M.P_HARGROVE.x, M.P_HARGROVE.y), if L.con_auto then lontano_da(p, M.P_STANIER.x, M.P_STANIER.y) else math.huge)
        L.da = if da < math.huge then da else L.da
        if da < math.huge and da > M.VIA and not sul_tetto() then
            annulla(string.format("Jason a %.0f m", da), nil, true)
            return
        end
    end
    if not L.da or L.da <= M.CERTO or sul_tetto() then -- da quanto Jason e' abbastanza vicino, in questa fase
        L.presso += dt
    end
    local q = L.cose[L.i] -- quello che si sta preparando puo' sparire o morire
    if q and q.h and (not esiste(q.h) or (q.tipo == "persona" and chiedi("ENTITY::IS_ENTITY_DEAD", "h->b", q.h) == true)) then
        annulla(q.nome .. " non c'e' piu'")
        return
    end
    FARE[L.fase](L, q, p, dt)
end

function M.occupato(): boolean
    return lavoro ~= nil
end
-- si puo' chiedere al gioco qualcosa di nuovo
function M.libero(): boolean
    for _, n in da_togliere do
        if not n.rimandata then
            return false
        end
    end
    return not lavoro and not uscita and not Veicoli.recente("intro")
end
-- niente di nostro in giro: passo non serve
function M.riposo(): boolean
    return not lavoro and not uscita and not S and not M.sola and #nostri == 0 and #da_togliere == 0 and next(modelli) == nil and (not Brindisi or Brindisi.riposo())
end
local function comincia(nome: string, cose: { any })
    M.occupato_da_altri = false
    lavoro = { nome = nome, cose = cose, fatti = {}, i = 0, t = 0, presso = 0, fase = "prossimo", inizio = orologio }
end
function M.crea_montagne()
    local P = M.P_MONTAGNE
    comincia("Montagne", { { tipo = "auto", nome = "Montagne", modello = MONTAGNE, x = P.x, y = P.y, z = P.z, dir = P.dir } })
end
-- rifiutata = Jason ha gia' detto di no una volta: il dialogo e' quello corto
-- senza = si fa senza la Stanier
-- altro.davanti = Jason gli arriva di fronte: nessuna battuta di spalle, e non c'e' da voltarsi
-- altro.cofano = Hargrove appoggiato alla Stanier, con la birra (assalto_brindisi.luau): il suo punto si ricalcola dall'auto vera
-- altro = un incontro di promozione (assalto_promozioni.luau): { hargrove, stanier?, alto, battute = { { id, testo?, prima? }, gira? } }, senza scelta in
--   fondo; gira = a quale battuta si volta (senza, la seconda). I due punti valgono finche' la scena non e' tolta (M.ferma). alto = su un tetto: conta anche l'altezza, e dopo resta li'
function M.crea_scena(p: string, rifiutata: boolean, senza: boolean?, altro: any)
    if altro then
        M.punti(altro)
    end
    M.occupata = nil
    local P, H = M.P_STANIER, M.P_HARGROVE
    local q = { tipo = "auto", nome = "Stanier", modello = STANIER, x = P.x, y = P.y, z = P.z, dir = P.dir }
    local lontano = if altro and altro.cofano then 1 else 0 -- nasce un metro fuori dall'auto, poi ci si appoggia
    local cose: { any } = { q, { tipo = "persona", nome = "Hargrove", modello = HARGROVE, x = H.x - math.sin(H.dir) * lontano,
        y = H.y + math.cos(H.dir) * lontano, z = H.z, dir = H.dir } }
    local e = Veicoli.sospesa("intro", "Stanier", P)
    if altro and not altro.stanier then -- qui l'auto non c'e'
        table.remove(cose, 1)
    elseif altro and altro.cofano then -- qui serve: se non si puo' mettere ci pensa rinuncia_auto
        if senza or (e and not e.h) then
            M.occupata = if senza then "da qui non si ritroverebbe" else "quella di prima non si e' ancora ritrovata"
            scrivi("niente Stanier, si riprova: " .. M.occupata)
            return
        end
    elseif senza or (e and not e.h) then
        scrivi("scena senza la Stanier: " .. (if senza then "da qui non si ritroverebbe" else "quella di prima non si e' ancora ritrovata"))
        table.remove(cose, 1)
    end
    -- conta solo il punto esatto della Stanier: se c'e' un'altra auto (magari quella di Jason) l'incontro si fa lo stesso, senza la nostra
    for _, h in if cose[1] == q and not (altro and altro.cofano) then Veicoli.vicini(p, "auto") or {} else {} do
        if lontano_da(h, P.x, P.y) < 3 and not non_occupa(altro, q, h) and not (e and e.h == h) and not (modello(h) == STANIER and sembra_nostra(q, h)) then
            scrivi("il posto della Stanier e' occupato: scena senza la nostra auto")
            table.remove(cose, 1)
            break
        end
    end
    comincia("Scena", cose)
    lavoro.rifiutata, lavoro.altro, esito = rifiutata, altro, nil
    lavoro.con_auto = cose[1] == q
    modello_pronto(HARGROVE) -- si carica intanto
end

---------------------------------------------------------------- posa di Hargrove

-- In piedi al punto dell'utente, a braccia conserte, senza bloccarlo: si blocca solo se non resta alla sua altezza, e si sblocca
-- prima di rompere la posa. POSA.ora: { h, n, quale, fase, t, prove, cadute, guarda_t }
function POSA.vai(P: any, f: string)
    P.fase, P.t = f, 0
end
function POSA.sblocca()
    local P = POSA.ora
    if P and P.bloccata and ancora_sua(P.n) then
        if not P.n.gelo then
            call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", P.h, false)
        end
        P.bloccata = nil
    end
end
-- appoggiato all'auto ha in mano un oggetto della posa: finisce con lei, prima di togliere Hargrove, se no resta in aria
function POSA.finisci()
    local P = POSA.ora
    POSA.sblocca()
    POSA.ora = nil
    if P and P.pose == APPOGGIATO and ancora_sua(P.n) then
        call("TASK::CLEAR_PED_TASKS", "h,b,b->", P.h, true, true)
    end
end
function POSA.comincia(n: any)
    local pose = if S and S.cofano then APPOGGIATO else POSE
    POSA.ora = { h = n.h, n = n, pose = pose, quale = (if pose == POSE then POSA.buona else nil) or 1, prove = 0, cadute = 0, guarda_t = 0 }
    POSA.metti(POSA.ora)
end
function POSA.sposta(P: any)
    local V = M.P_HARGROVE
    -- i primi due "true" come Kerosene: con "false" il gioco cancella la posa in corso (visto in gioco, 24/12)
    call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", P.h, V.x, V.y, V.z, true, true, false, -1.0)
    local ora = numero("ENTITY::GET_ENTITY_HEADING", "h->f32", P.h)
    if not ora or math.abs((math.deg(ora - V.dir) + 180) % 360 - 180) > 1 then
        call("ENTITY::SET_ENTITY_HEADING", "h,f32->", P.h, V.dir)
    end
end
function POSA.metti(P: any)
    P.prove += 1
    POSA.sblocca()
    call("TASK::CLEAR_PED_TASKS", "h,b,b->", P.h, true, true)
    POSA.sposta(P)
    POSA.vai(P, "messo")
end
-- in posa, o senza: serve la bottiglia a terra?
function POSA.birra(P: any?)
    if S and S.cofano then
        Brindisi.sua(P == nil or P.pose[P.quale] ~= BEVE)
    end
end
-- la persona e' caduta?
function POSA.controlla(P: any)
    local x, _, z = pos(P.h)
    if x and math.abs(z - M.P_HARGROVE.z) > 0.3 then
        P.cadute += 1
        scrivi(string.format("posa: altezza %.2f invece di %.2f", z, M.P_HARGROVE.z))
        if P.cadute <= 2 then
            POSA.metti(P)
        else -- resta in piedi dov'e', senza posa
            POSA.sblocca()
            POSA.ora = nil
            call("TASK::CLEAR_PED_TASKS", "h,b,b->", P.h, true, true)
            call("TASK::TASK_STAND_STILL", "h,i32->", P.h, -1)
            POSA.birra()
        end
    end
end
function POSA.passo(dt: number)
    local P = POSA.ora
    if not P then
        return
    end
    P.t += dt
    if P.fase == "messo" then
        if P.t >= 0.2 and not P.n.gelo then -- da fermo la posa non parte
            local ok = call(POSA_CMD, "h,u32,i32,b,u32,f32,b->", P.h, P.pose[P.quale], -1, true, 0, -1.0, false)
            POSA.vai(P, if ok then "parte" else "ferma")
        end
        return
    elseif P.fase == "ferma" then
        return
    end
    local attiva = chiedi("PED::IS_PED_USING_SCENARIO_HASH", "h,u32->b", P.h, P.pose[P.quale])
    if P.fase == "parte" and attiva then
        local V = M.P_HARGROVE
        local ex, ey, ez = pos(P.h)
        if not ex or dist(ex, ey, V.x, V.y) > 0.02 or math.abs(ez - V.z) > 0.02 then
            POSA.sposta(P)
        end
        if P.cadute > 0 or P.pose == APPOGGIATO then -- l'auto lo spingerebbe
            P.bloccata = true
            call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", P.h, true)
        end
        POSA.birra(P)
        POSA.vai(P, "posa")
    elseif (P.fase == "parte" and P.t > 3) or (P.fase == "posa" and attiva == false) then
        if P.prove < 3 then
            POSA.metti(P)
        elseif P.quale < #P.pose then
            scrivi("posa " .. esa(P.pose[P.quale]) .. " non tenuta dal gioco, passo alla prossima")
            P.quale += 1
            P.prove = 0
            POSA.metti(P)
        elseif P.pose == APPOGGIATO then
            scrivi("non si appoggia all'auto: in piedi, a braccia conserte")
            P.pose, P.quale, P.prove = POSE, POSA.buona or 1, 0
            POSA.metti(P)
        else
            scrivi("nessuna posa tenuta dal gioco")
            POSA.birra()
            POSA.vai(P, "ferma")
        end
    end
    P.guarda_t += dt
    if P.guarda_t >= 0.5 and P.fase == "posa" then
        P.guarda_t = 0
        if P.t > 3 and P.pose == POSE then
            POSA.buona = P.quale
        end
        POSA.controlla(P)
    end
end

---------------------------------------------------------------- battute e scelta

local INC = { "inc_00", "inc_00b", "inc_01", "inc_02", "inc_03", "inc_04", "inc_05", "inc_06", "inc_07", "inc_08", "inc_09", "inc_10",
    "inc_11", "inc_12", "inc_13", "inc_14", "inc_15", "inc_16" }
local BIS = { "bis_01", "bis_02", "bis_03", "bis_04", "bis_05" }

local function cambia(f: string)
    S.fase, S.t = f, 0
end
-- la battuta detta a voce, finche' suona (assalto_voce.luau): { id, testo, n (Hargrove), sub, dopo (secondi di pausa), t (durata a lettere),
-- rotta = interrotta, rifatta = gia' ridetta una volta, tempo = secondi che restano al solo sottotitolo, se la voce non c'e' }.
-- Fuori da S: "rea_colpo" finisce mentre Hargrove se ne va
local detta: any = nil
-- K.voce(id, chi) quando comincia una battuta: true = la voce e' partita. K.voce(nil) quando si interrompe o finisce
local function voce(id: string?, h: string?): boolean
    if K.voce then
        local ok, si = pcall(K.voce, id, h)
        return ok and si == true
    end
    return false
end
local function zitta()
    local sub = if detta then detta.sub elseif S then S.sub else nil
    if sub then
        pcall((vise :: any).subtitle.clear, sub)
    end
    if detta or (S and S.parla) then
        voce(nil)
    end
    detta, M.sola = nil, nil
    if S then
        S.sub, S.parla = nil, nil
    end
end
local CON_VOCE = 12 -- secondi chiesti per il sottotitolo di una battuta a voce: la piu' lunga ne dura 8,9, e lo toglie zitta()
-- una battuta: sottotitolo, o avviso col titolo dato se il gioco lo rifiuta. Torna il sottotitolo, quanto dura e se la dice la voce di h o di Jason.
-- gia = il testo, se non e' quello di T; muta = solo il sottotitolo
function M.mostra(id: string, lunga: number, titolo: string, gia: string?, h: string?, muta: boolean?): (any, number, boolean)
    local testo = gia or K.T(id)
    local lettere = string.gsub(testo, "[\128-\191]", "") -- le accentate contano una volta; nel gioco la libreria utf8 non c'e'
    local t = math.clamp(1.3 + #lettere * 0.055, 2.2, 7) * lunga
    local parte = not muta and voce(id, h)
    local okN, nome = pcall(K.parlante or function() return nil end, id) -- come il gioco: solo se "Nomi dei parlanti" e' acceso
    local riga_sub = if okN and nome then nome .. ": " .. testo else testo
    local sub: any = nil
    for _, s in if parte then { CON_VOCE, t } else { t } do
        local ok, r = pcall(function()
            return (vise :: any).subtitle.show(riga_sub, math.floor(s * 1000))
        end)
        if ok and r and r ~= 0 then
            sub = r
            break
        end
    end
    if not sub then
        K.avviso(titolo, testo)
    end
    return sub, t, parte
end
-- con la voce dura quanto la voce; senza, a lettere (e le righe dette di spalle restano un po' di piu')
-- di nuovo = la battuta interrotta, che si ridice: una volta con la voce, poi solo col sottotitolo
local function riga(id: string, testo: string?, di_nuovo: any)
    local sola = di_nuovo ~= nil and di_nuovo.sola
    zitta()
    local al_mare = S and S.mare and S.fase == "dialogo"
    local dopo = if al_mare then 1 else 0 -- di spalle, dopo c'e' una pausa
    local n, muta = if S and not sola then S.h else di_nuovo.n, di_nuovo ~= nil and di_nuovo.rifatta == true
    local sub, t, parte = M.mostra(id, if al_mare then 1.25 else 1, "Hargrove / Jason", testo, n.h, muta)
    if parte or di_nuovo then
        detta = { id = id, testo = testo, n = n, sub = sub, dopo = 0.35 + dopo, t = t, rifatta = di_nuovo ~= nil, tempo = if parte then nil else t, sola = sola }
        M.sola = sola or nil
    end
    if S and not sola then
        S.sub, S.parla, S.riga_t = sub, true, if detta then math.huge else t + dopo
    end
end
-- una battuta fuori dagli incontri: i dipendenti della Paradise Taxi (assalto_prova.luau). h = chi la dice, se non e' Jason. Con la voce la segue
-- voce_passo e M.sola resta vero finche' non e' finita; senza, tutto come M.mostra
function M.dice(id: string, titolo: string, h: string, muta: boolean): (any, number, boolean)
    zitta()
    local sub, t, parte = M.mostra(id, 1, titolo, nil, h, muta)
    if parte then
        detta = { id = id, n = { h = h }, sub = sub, dopo = 0.35, t = t, sola = true }
        M.sola = true
    end
    return sub, t, parte
end
function M.taci()
    if detta and detta.sola then
        zitta()
    end
end
-- a ogni tick, finche' una battuta suona. In pausa tace, e poi si ridice da capo
local function voce_passo(dt: number, fermo: boolean)
    local d = detta
    if not d then
        return
    elseif fermo then
        if not d.rotta and not d.tempo then
            zitta()
            d.rotta, d.sub, detta, M.sola = true, nil, d, d.sola
        end
        return
    elseif not S and not uscita and not d.sola then -- la scena non c'e' piu'
        zitta()
        return
    end
    local come = "finita"
    if d.tempo then -- senza voce: il sottotitolo resta il tempo di leggerlo
        d.tempo -= dt
        come = if d.tempo > 0 then "suona" else come
    elseif d.rotta then
        come = "tolta"
    elseif K.voce_passo then
        come = K.voce_passo(dt)
    end
    if come == "suona" then
        return
    elseif come == "muta" then -- partita, ma non si e' sentita
        d.tempo = d.t
    elseif come == "tolta" then
        riga(d.id, d.testo, d)
    else
        zitta()
        if S then
            S.riga_t = d.dopo
        end
    end
end
-- il pulsante per saltare la battuta: uno nuovo dopo ogni pressione
local function tasto(si: boolean, dt: number): boolean
    S.pr_t = (S.pr_t or 1) + dt
    if S.pr and (not si or (S.pr_t >= 1 and not Prompt.exists(S.pr))) then
        pcall(Prompt.remove, S.pr)
        S.pr = nil
    end
    if not si then
        S.pr_t = nil
        return false
    end
    if S.pr_t >= 1 then
        S.pr_t = 0
        if not S.pr then
            local x, y, z = pos(S.h.h)
            if x then
                local ok, id = pcall(Prompt.at, x, y, z + 1.0, K.T("avanti"))
                S.pr = if ok then id else nil
            end
        end
    end
    if S.pr and Prompt.pressed(S.pr) then
        tasto(false, 0)
        S.pr_t = 0 -- un secondo prima del prossimo: tenendo premuto non si saltano piu' righe
        return true
    end
    return false
end
local function parla(lista: { any }, dopo: string)
    S.lista, S.i, S.dopo, S.riga_t = lista, 0, dopo, 0
    cambia("dialogo")
end
local function chiudi_menu()
    if S.menu then
        pcall(GameUI.close_menu)
    end
    S.menu = nil
end
local function apri_menu()
    local questo, gettone = S, {}
    S.menu = gettone
    local t0 = S.tempo
    local function valida(): boolean
        return S == questo and S.menu == gettone and S.fase == "scelta"
    end
    local ok, si, err = pcall(GameUI.menu, { K.T("sc_accetta"), K.T("sc_rifiuta") }, {
        on_select = function(i: number)
            if not valida() then
                return
            end
            S.menu = nil
            if S.tempo - t0 < 0.8 then -- e' ancora il tasto che ha saltato la battuta: si riapre
                return
            end
            scrivi("scelta " .. i)
            if i == 1 then
                parla({ "acc_01", "acc_02", "acc_03", "acc_04", "acc_05", "acc_06" }, "accettato")
            else
                parla(if S.rifiutata then { "bis_no" } else { "rif_01", "rif_02" }, "rifiutato")
            end
        end,
        on_cancel = function()
            if valida() then
                S.menu = false -- chiuso: si riapre alla prossima battuta di Hargrove
            end
        end,
    })
    if not ok or not si then
        S.menu = false
        M.menu_errore = true -- lo conta assalto_intro
        scrivi("scelta non mostrata, " .. tostring(if ok then err else si))
    end
end

---------------------------------------------------------------- Hargrove

local function alza() -- fuori dalla posa: prima si sblocca
    POSA.sblocca()
    POSA.ora = nil
    call("TASK::CLEAR_PED_TASKS", "h,b,b->", S.h.h, true, true)
end
local function guarda(p: string, dt: number)
    S.guarda_t -= dt
    if S.guarda_t > 0 then
        return
    end
    S.guarda_t = 2.2
    local x, y = pos(S.h.h)
    local jx, jy = pos(p)
    local d = numero("ENTITY::GET_ENTITY_HEADING", "h->f32", S.h.h)
    if x and jx and d and S.giri < 5 and math.abs((math.deg(math.atan2(x - jx, jy - y) - d) + 180) % 360 - 180) > 35 then
        S.giri += 1
        S.fermo = false
        call("TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32,f32,f32,f32->", S.h.h, p, 2000, 0.0, 0.0, 0.0)
    elseif not S.fermo then
        S.fermo, S.giri = true, 0
        call("TASK::TASK_STAND_STILL", "h,i32->", S.h.h, -1)
    end
end
-- se ne va a piedi, via da Jason, e sparisce quando non si vede; con "resta" aspetta li', nel primo incontro seduto
-- nella Stanier (sale). La Stanier resta li' e passa al gioco; se lui e' dentro si toglie con lui
local function esce(perche: string)
    uscita = { n = S.h, giro = 0.5, k = 0, fermo = 0, resta = S.resta, z = M.P_HARGROVE.z,
        auto = if perche == "accettato" and M.RESTA and not S.battute and scena then scena.n else nil }
    if S.forse then
        M.intoccabile(S.h.h, false)
    end
    S, esito = nil, perche
end
local function molla_auto(via: boolean?)
    local n = M.di("Stanier")
    if n and (M.prova or via) then -- lui era dentro
        table.remove(nostri, table.find(nostri, n))
        table.insert(da_togliere, n)
    elseif n then
        table.remove(nostri, table.find(nostri, n))
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", n.h, false, true)
        lascia(n)
    end
    scena = nil
end
local salvo, nodo, nodo_dir = buffer.create(32), buffer.create(32), buffer.create(16)
-- c'e' una strada a meno di 6 metri? Nel dubbio si'
local function in_strada(x: number, y: number, z: number): boolean
    local ok, si = call("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", "v3,buf,buf,i32->b", x, y, z, nodo, nodo_dir, 1)
    return not ok or (si == true and dist(x, y, buffer.readf32(nodo, 0), buffer.readf32(nodo, 4)) < 6)
end
M.base.in_strada = in_strada
-- a piedi fino alla Stanier e al posto di guida, poi fermo: nessun ordine di guida, motore e fari li tiene spenti spegni, le porte si richiudono.
-- Due ordini; se non ci riesce lo si mette dentro solo se Jason non guarda; se no resta in piedi dov'e'
local LATO, MUSO, PORTA = 1.7, 4, 0.4 -- metri dal centro della Stanier: di fianco, davanti al muso, e quanto la portiera del guidatore e' piu' avanti
-- a piedi fino alla portiera del guidatore, girando davanti al muso: dato subito l'ordine di salire, entra da quella piu' vicina, del passeggero, e
-- scivola al volante (visto in gioco il 27/12). true = c'e', o non ci arriva: si sale
local function alla_portiera(u: any): boolean
    local a, w = u.auto, u.verso
    local x, y = pos(u.n.h)
    local ax, ay = pos(a.h)
    local d = numero("ENTITY::GET_ENTITY_HEADING", "h->f32", a.h)
    if not x or not ax or not d then
        return true
    end
    local fx, fy = -math.sin(d), math.cos(d) -- avanti; a sinistra e' (-fy, fx)
    local function punto(avanti: number, sinistra: number): any
        return { x = ax + fx * avanti - fy * sinistra, y = ay + fy * avanti + fx * sinistra }
    end
    if not w then
        w = { t = 0, i = 0, fermo = 0, dove = { punto(MUSO, LATO), punto(PORTA, LATO) } }
        if (x - ax) * -fy + (y - ay) * fx > 0 then -- e' gia' dal lato giusto
            table.remove(w.dove, 1)
        end
        u.verso = w
    end
    w.t += 0.5
    w.fermo = if w.x and dist(x, y, w.x, w.y) < 0.1 then w.fermo + 0.5 else 0
    w.x, w.y = x, y
    local q = w.dove[w.i]
    if w.t > 14 then
        scrivi("Hargrove non arriva alla portiera del guidatore: sale da dov'e'")
        return true
    elseif q and dist(x, y, q.x, q.y) > (if w.dove[w.i + 1] then 1.5 elseif w.fermo >= 1 then 2 else 0.8) then
        if w.fermo >= 3 then -- si e' fermato lontano: di nuovo
            w.fermo = 0
        else
            return false
        end
    else
        w.i += 1
        q = w.dove[w.i]
        if not q then
            return true
        end
    end
    return not call("TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", u.n.h, q.x, q.y, u.z - 1, 1.0, VUOTO, false, 0, -1.0)
end
local function sale(u: any)
    local a = u.auto
    if a.guidata or not ancora_sua(a) then
        if not u.seduto then -- l'ordine di salire non resta attivo: tirerebbe fuori Jason
            call("TASK::TASK_STAND_STILL", "h,i32->", u.n.h, -1)
        end
        u.auto = nil
        return
    end
    local dentro = chiedi("PED::IS_PED_IN_VEHICLE", "h,h,b,b,b->b", u.n.h, a.h, false, false, false) == true
    if dentro ~= (u.seduto == true) then
        u.seduto = dentro
        if dentro then
            spegni(a.h, true, true) -- di nuovo: salendo il gioco potrebbe averlo rimesso. Chiude anche le porte
            scrivi(string.format("Hargrove e' seduto nella Stanier dopo %.1f s, a piedi %.1f", u.sale or 0, if u.verso then u.verso.t else 0))
        else -- ne e' uscito: non lo si rimanda dentro
            scrivi("Hargrove e' sceso dalla Stanier")
            u.auto = nil
        end
    end
    if dentro or not u.auto then
        return
    end
    if not a.spenta then
        a.spenta = true
        spegni(a.h, true, true)
    end
    if not u.sale and not alla_portiera(u) then
        return
    end
    local t = u.sale or 0
    u.sale = t + 0.5
    if t == 0 or t == 18 then
        call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", a.h, 1) -- 1 = aperta: da chiusa non ci sale
        call("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", u.n.h, a.h, 20000, -1, 1.0, 1)
    elseif t >= 40 then
        scrivi("Hargrove non sale sulla Stanier: resta in piedi")
        call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", a.h, 2)
        call("TASK::TASK_STAND_STILL", "h,i32->", u.n.h, -1)
        riaccendibile(a)
        u.auto = nil
    elseif t >= 30 and chiedi("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", u.n.h) == false then
        call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", u.n.h, a.h, -1)
    end
end
local function uscita_passo(p: string, dt: number)
    local u = uscita
    u.giro += dt
    if u.giro < 0.5 then
        return
    end
    u.giro = 0
    local x, y, z = pos(u.n.h)
    local via = not x or not ancora_sua(u.n)
    if not via and u.auto then
        sale(u)
    end
    if not via and u.resta then -- sul tetto, o in riva all'acqua, resta dov'e', finche' Jason non scende o non e' lontano; e non sparisce mai davanti a lui
        local da, visto = lontano_da(p, x, y), chiedi("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", u.n.h) ~= false
        visto = visto or (u.seduto == true and u.auto ~= nil and chiedi("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", u.auto.h) ~= false)
        if not (da > 150 or M.dislivello(p, u.z) > M.SOTTO or (da > 40 and not visto)) then
            return
        end
        table.insert(da_togliere, u.n)
        via = true
    elseif not via then
        local da = lontano_da(p, x, y)
        if da > 60 or (da > 25 and chiedi("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", u.n.h) == false) then
            table.insert(da_togliere, u.n)
            via = true
        end
    end
    if via then
        POSA.finisci() -- appoggiato all'auto era rimasto in posa
        local i = table.find(nostri, u.n)
        if i then
            table.remove(nostri, i)
        end
        uscita = nil
        molla_auto(u.seduto and u.auto ~= nil)
        if casa and not S then -- finito un incontro di promozione: valgono di nuovo i punti del primo
            M.punti(nil)
        end
        return
    end
    if u.meta and dist(x, y, u.meta.x, u.meta.y) < 2 then
        return -- arrivato: aspetta li' di non essere visto
    end
    u.fermo = if u.x and dist(x, y, u.x, u.y) < 0.3 then u.fermo + 1 else 0
    u.x, u.y = x, y
    if u.k < 16 and (not u.meta or u.fermo >= 10) then -- un punto alla volta; se dopo 5 secondi non si muove, un altro
        local jx, jy = pos(p)
        local ang = (if jx then math.atan2(y - jy, x - jx) else 0) + math.rad(({ 0, 45, -45, 90, -90, 135, -135, 180 })[u.k % 8 + 1])
        -- 12: niente interni, niente acqua (come i rinforzi); prima i marciapiedi, poi un terreno fuori dalle strade
        local marciapiede = u.k < 8
        local ok, si = call("PATH::GET_SAFE_COORD_FOR_PED", "v3,b,buf,i32->b", x + math.cos(ang) * 45, y + math.sin(ang) * 45, z, marciapiede, salvo, 12)
        u.k += 1
        if ok and si == true then
            local mx, my, mz = buffer.readf32(salvo, 0), buffer.readf32(salvo, 4), buffer.readf32(salvo, 8)
            local d = dist(x, y, mx, my)
            if d > 20 and d < 90 and math.abs(mz - z) < 5 and (marciapiede or not in_strada(mx, my, mz)) then
                u.meta, u.fermo = { x = mx, y = my }, 0
                call("TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", u.n.h, mx, my, mz, 1.0, VUOTO, false, 0, -1.0)
            end
        end
    end
end

---------------------------------------------------------------- passaggi dell'incontro

local function rientra(perche: string) -- torna alla posa; per riparlargli bisogna prima allontanarsi
    scrivi("torna alla posa: " .. perche)
    chiudi_menu()
    tasto(false, 0)
    S.esci, S.dopo, S.mare = true, nil, nil
    if S.cofano then
        Brindisi.rimetti("dialogo interrotto")
    end
    cambia("rientro")
end
local DOPO: { [string]: () -> () } = {
    scelta = function()
        S.zitto, S.menu = 0, nil
        cambia("scelta")
    end,
    accettato = function()
        esce("accettato")
    end,
    finito = function() -- promozione: non c'e' niente da scegliere
        esce("finito")
    end,
    rifiutato = function()
        S.rifiutata = true
        esito = "rifiutato"
        rientra("Jason ha rifiutato")
    end,
}
local function armato(p: string): boolean
    return chiedi("WEAPON::IS_PED_ARMED", "h,i32->b", p, 6) == true and not (Brindisi and Brindisi.tiene(p)) -- la birra in mano non e' un'arma
end
local function colpito(perche: string)
    scrivi("Hargrove se ne va: " .. perche)
    chiudi_menu()
    tasto(false, 0)
    riga("rea_colpo")
    alza()
    esce("colpo")
end
-- lontano o in auto prima di aver risposto, o prima che Hargrove abbia finito
local function a_meta(): boolean
    return S.dopo == "scelta" or S.dopo == "finito"
end
local function andato(p: string): boolean
    return a_meta() and (S.da > 6 or in_auto(p) == true)
end

-- durante una rissa li' vicino non deve morire
function M.intoccabile(h: string, si: boolean)
    call("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", h, si)
end
-- quattro volte al secondo
local FASI: { [string]: (string, number) -> () } = {}
function FASI.posa(_p, _dt)
    local P = POSA.ora
    if not P or P.fase == "posa" or P.fase == "ferma" or S.t > 20 then
        cambia("attesa")
    end
end
function FASI.attesa(p, dt)
    S.via = if S.da > (if S.alto then LUNGO else M.VIA) then (S.via or 0) + dt else 0
    if S.via > (if S.alto then 15 else 0) then -- l'ascensore puo' passare da un interno, lontano per un attimo
        scrivi(string.format("scena tolta: Jason a %.0f m da Hargrove, che e' a %.0f m dal suo punto", S.da, lontano_da(S.h.h, M.P_HARGROVE.x, M.P_HARGROVE.y)))
        POSA.finisci()
        scena, S, esito = nil, nil, "lontano"
        sgombera()
    elseif S.da > 6 then
        S.esci = false
    elseif S.da < PARLA and S.giu == 0 and not S.guai and not S.esci and not M.stelle and in_auto(p) == false then
        S.guarda_t, S.giri, S.fermo, S.arma_basta = 0, 0, false, false
        S.presa = nil
        S.mare = if S.cofano or S.davanti then nil elseif S.battute then (S.battute.gira or 2) - 1 elseif S.rifiutata then 1 else 2 -- quante righe dice di spalle, prima di girarsi
        parla(S.battute or (if S.rifiutata then BIS else INC), if S.battute then "finito" else "scelta")
    end
end
-- finite le righe dette di spalle lascia la posa, si gira verso Jason e poi continua
function FASI.gira(_p, _dt)
    if S.t >= 1.5 then
        cambia("dialogo")
    end
end
function FASI.dialogo(_p, _dt) end -- vedi battuta
-- ha offerto la birra: S.offerta secondi per prenderla. Il pulsante si guarda a ogni tick (M.passo)
function FASI.birra(p, dt)
    if S.presa then -- "A Pete" si dice quando Jason ha la birra in mano, o la sua bottiglia e' a terra. In tutto mai piu' di otto secondi
        if not Brindisi.servita(p, dt) and S.t < 8 then
            return
        end
    elseif S.premuto then
        S.presa, S.premuto, S.t = true, nil, 0
        scrivi("Jason prende la birra")
        Brindisi.prende()
        return
    elseif S.t >= S.offerta or not (Brindisi.offre() or Brindisi.arriva()) then
        S.presa = false
        Brindisi.basta()
        scrivi(if S.t >= S.offerta then "Jason non prende la birra" else "niente birra da prendere")
    else
        return
    end
    S.riga_t = 0
    cambia("dialogo")
end
function FASI.scelta(_p, _dt)
    if S.menu == nil then
        apri_menu()
    elseif S.t >= 12 then
        S.t = 0
        S.zitto += 1
        if S.zitto >= 3 then
            rientra("nessuna risposta")
            return
        end
        riga("rea_zitto_" .. S.zitto)
        if S.menu == false then
            S.menu = nil
        end
    end
end
function FASI.arma(p, _dt)
    if S.t < 2 or detta then
        return
    elseif armato(p) then
        if S.t < 8 then
            return
        end
        S.arma_basta = true -- potrebbe essere una lettura sbagliata: la storia non si ferma qui
        scrivi("arma ancora in mano, vado avanti")
    end
    if S.torna == "dialogo" then -- si ripete la battuta interrotta
        S.i, S.riga_t = math.max(0, S.i - 1), 0
        cambia("dialogo")
    else
        DOPO.scelta()
    end
end
function FASI.rientro(_p, _dt)
    if S.t >= 2.5 and not detta then
        zitta()
        if not (S.cofano and POSA.ora) then -- appoggiato all'auto non si era mosso
            POSA.comincia(S.h)
        end
        cambia("attesa")
    end
end

-- a ogni tick: la durata della battuta e il pulsante per saltarla
local function battuta(dt: number)
    S.riga_t -= dt
    if S.i > 0 and tasto(true, dt) then
        S.riga_t = 0
    end
    if S.riga_t > 0 then
        return
    end
    if S.mare and S.i >= S.mare then
        S.mare = nil
        tasto(false, 0)
        zitta()
        alza()
        cambia("gira")
        return
    end
    local b = S.lista[S.i + 1]
    while type(b) == "table" and ((b.se ~= nil and b.se ~= (S.presa == true)) or (b.birra and (S.presa ~= nil or not S.cofano))) do -- vale solo se la birra l'ha presa, o no
        S.i += 1
        b = S.lista[S.i + 1]
    end
    if type(b) == "table" and b.birra then
        S.i += 1
        S.offerta, S.premuto = b.birra, nil
        tasto(false, 0)
        zitta()
        cambia("birra")
        return
    end
    if type(b) == "table" and b.prima and S.silenzio ~= b then -- una pausa prima di questa
        S.silenzio, S.riga_t = b, if S.presa and b.prima_presa then b.prima_presa else b.prima
        zitta()
        return
    end
    S.i += 1
    if type(b) == "table" then
        riga(b.id, b.testo)
    elseif b then
        riga(b)
    else
        tasto(false, 0)
        zitta()
        DOPO[S.dopo]()
    end
end
local lento, mezzo, turno, resto = 0, 0, false, 0
-- i pezzi della Stanier: un giro si' e uno no, al posto della creazione. Cosi' in un giro non si fa mai di piu'
local function tinta_passo()
    local T = tinta
    if not table.find(nostri, T.n) or not ancora_sua(T.n) or guarda_guidata(T.n) then
        tinta = nil
        return
    end
    T.m.t += T.dt
    T.dt = 0
    TINTA[T.m.fase](T.m, T.n.h)
    if T.m.fase == "fatto" then
        tinta = nil
    end
end
-- due volte al secondo, con la scena in piedi. L'auto si e' mossa di qualche centimetro (ruote nuove, terreno arrivato dopo)? Hargrove ci si riappoggia, finche'
-- Jason e' lontano. E quando c'e' tutto, una riga nel log
local function rifinisci()
    if S.cofano and scena and not tinta and not scena.n.gelo and S.fase == "attesa" and S.da > 40 and S.da < math.huge and (S.riappoggi or 0) < 3 then
        local H, V = Brindisi.appoggio_vero(scena.n.h), M.P_HARGROVE
        local z = if H then H.z else nil
        if H and S.auto_z and math.abs(z - S.auto_z) <= 0.005 and dist(H.x, H.y, V.x, V.y) + math.abs(H.z - V.z) > 0.04 then
            S.riappoggi = (S.riappoggi or 0) + 1
            scrivi(string.format("la Stanier si e' assestata, %.2f m: Hargrove ci si riappoggia", H.z - V.z))
            M.rimetti_posa()
            return
        end
        S.auto_z = z
    end
    if S.inizio and S.fase ~= "posa" and not tinta and not (S.h.gelo or (scena and scena.n.gelo)) and not (S.cofano and Brindisi.manca()) then
        scrivi(string.format("scena pronta: Jason a %.0f m, dopo %.1f s", S.da, orologio - S.inizio))
        S.inizio = nil
    end
end
-- fermo = in pausa: si finisce solo di creare e di togliere
function M.passo(p: string, dt: number, fermo: boolean)
    orologio += dt
    togli_passo(dt)
    resto += dt
    turno = tinta ~= nil and not turno
    if tinta then
        tinta.dt = (tinta.dt or 0) + dt
    end
    if turno then
        tinta_passo()
    else
        local d = resto
        resto = 0
        lavoro_passo(p, d)
    end
    lento += dt
    mezzo += dt
    voce_passo(dt, fermo)
    if S and not fermo then
        S.t += dt
        S.tempo += dt
        -- lo sparo dura un attimo: si guarda a ogni tick, solo da vicino
        if S.da < 15 and S.fase ~= "posa" and not S.guai and chiedi("PED::IS_PED_SHOOTING", "h->b", p) == true then
            colpito("sparo vicino")
        elseif S.fase == "dialogo" then
            battuta(dt)
        elseif S.fase == "birra" and S.presa == nil and not S.premuto then
            S.premuto = Brindisi.tasto(dt, not armato(p))
        end
    end
    if mezzo >= 0.5 then
        mezzo = 0
        for _, n in nostri do
            if ancora_sua(n) then
                guarda_guidata(n)
                tieni(n, p)
            end
        end
        if scena and (scena.n.guidata or not ancora_sua(scena.n)) then
            if ancora_sua(scena.n) then -- presa da Jason: non le si lascia il freno tirato, ne' il motore che non parte
                riaccendibile(scena.n)
                call("VEHICLE::SET_VEHICLE_HANDBRAKE", "h,b->", scena.n.h, false)
            end
            scena = nil
        elseif scena then
            spegni(scena.n.h, false, scena.n.spenta)
        end
        if S and not fermo then
            rifinisci()
        end
        lascia_modelli()
    end
    if lento < 0.25 then
        return
    end
    local d = lento
    lento = 0
    if Brindisi and not Brindisi.riposo() then
        Brindisi.passo(d, S ~= nil or uscita ~= nil, scena ~= nil)
    end
    if fermo then
        return
    end
    if uscita then
        uscita_passo(p, d)
    end
    if not S then
        return
    end
    local S_guai = S.guai
    local x, y = pos(S.h.h)
    if not x or not ancora_sua(S.h) or chiedi("ENTITY::IS_ENTITY_DEAD", "h->b", S.h.h) == true then
        local via = not x or not ancora_sua(S.h)
        scrivi("scena tolta: Hargrove " .. (if via then "sparito" else "morto"))
        M.da_vicino = M.da_vicino or (S.da > M.CERTO and S.da < math.huge and not S.alto)
        M.ferma("Hargrove non c'e' piu'")
        esito = if S_guai then "guai" else "perso"
        return
    end
    -- caduto dal tetto, sprofondato nella sabbia o in acqua: la posa prova a rimetterlo su, ma intanto non si parla con nessuno (vedi FASI.attesa)
    local _, _, hz = pos(S.h.h)
    S.giu = if hz and math.abs(hz - M.P_HARGROVE.z) > M.CADUTO then (S.giu or 0) + d else 0
    if S.giu >= (if S.fase == "posa" or S.fase == "attesa" then 5 else 1) then
        scrivi(string.format("scena tolta: Hargrove e' a quota %.1f invece di %.1f", hz, M.P_HARGROVE.z))
        M.da_vicino = M.da_vicino or (S.da > M.CERTO and not S.alto)
        M.ferma("Hargrove caduto")
        esito = if S_guai then "guai" else "perso"
        return
    end
    if S.cofano and not scena then -- l'auto non c'e' piu': in piedi
        S.cofano = nil
        if POSA.ora then
            POSA.comincia(S.h)
        end
    end
    local da = lontano_da(p, x, y)
    if da == math.huge then -- la posizione di Jason non si legge: non vuol dire che e' lontano
        return
    end
    if (S.alto or (M.RESTA and not S.battute)) and M.dislivello(p, M.P_HARGROVE.z) > M.PIANO then -- sotto il tetto, a un altro piano, o in ascensore: ne' vicino ne' perso
        da = math.max(da, 30)
    end
    S.da = da
    POSA.passo(d)
    if S.fase ~= "posa" and not S.guai and chiedi("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "h,h,b,b->b", S.h.h, p, true, true) == true then
        colpito("colpito da Jason")
        return
    elseif andato(p) then
        if S.da < 30 then -- gia' sceso: non lo sentirebbe
            riga("rea_via")
        else
            zitta()
        end
        rientra(string.format("Jason a %.0f m o in auto", S.da))
        return
    elseif M.stelle and a_meta() then -- la polizia addosso: si ricomincia dopo
        zitta()
        rientra("stelle")
        return
    elseif (S.fase == "dialogo" or S.fase == "scelta") and not S.arma_basta and armato(p) then
        S.torna = S.fase
        chiudi_menu()
        tasto(false, 0)
        riga("rea_arma")
        cambia("arma")
        return
    end
    -- una rissa o una sparatoria li' attorno: si zitta, e appena Jason non guarda o e' lontano se ne va. Poi si rifa' tutto
    if M.quiete then
        local cosa = M.quiete.cosa(p, M.P_HARGROVE, d, true)
        if cosa == "forse" and not S.guai then -- visto una volta sola: intanto non deve morire
            if not S.forse then
                S.forse = true
                M.intoccabile(S.h.h, true)
            end
        elseif S.forse then
            S.forse = nil
            if cosa ~= "lotta" then
                M.intoccabile(S.h.h, false)
            end
        end
        if cosa == "lotta" then
            if not S.guai then
                M.intoccabile(S.h.h, true)
                scrivi("lotta vicino a Hargrove: la scena si interrompe")
                S.esci = true
                if S.fase ~= "posa" and S.fase ~= "attesa" and S.fase ~= "rientro" then
                    zitta()
                    rientra("lotta li' vicino")
                end
            end
            S.guai = 0
        elseif S.guai then
            S.guai += d
            if S.guai > 20 then
                S.guai = nil
                M.intoccabile(S.h.h, false)
            end
        end
        if S.guai and (S.da > 40 or not M.in_vista(p, M.P_HARGROVE)) then
            M.quiete.segna()
            local perche = "lotta li' vicino"
            local h = S.h.h
            M.ferma(perche)
            if esiste(h) then -- resta da togliere: intanto non deve morire
                M.intoccabile(h, true)
            end
            esito = "guai"
            return
        end
    end
    if not S.mare and not S.cofano and (S.fase == "gira" or S.fase == "dialogo" or S.fase == "scelta" or S.fase == "arma") then
        guarda(p, d)
    end
    FASI[S.fase](p, d)
end

---------------------------------------------------------------- per assalto_intro.luau

-- quello che si era creato e non si trovava e' ricomparso. "tieni" = lo adottera' la prossima creazione
local function ritrovata(e: any): string?
    local I = K.D.intro
    if e.tipo == "persona" then
        scrivi(e.nome .. ": arrivato troppo tardi, lo tolgo")
        table.insert(da_togliere, { h = e.h, tipo = "persona", nome = e.nome, modello = e.modello, x = e.x, y = e.y, z = e.z, guidata = false, prove = 0 })
        return nil
    elseif e.nome == "Montagne" then
        return if I and I.guidata ~= 1 and I.vet ~= 1 then "tieni" else nil
    end
    if casa and dist(e.x, e.y, M.P_STANIER.x, M.P_STANIER.y) < 5 then -- un incontro di promozione
        return "tieni"
    end
    return if I and (I.fase == "contatto" or I.fase == "incontro") then "tieni" else nil -- altrimenti resta al gioco
end
M.Brindisi = Brindisi
-- da F4: Hargrove si rimette dove dicono i valori nuovi
function M.rimetti_posa()
    local H = if S and S.cofano and scena then Brindisi.appoggio_vero(scena.n.h) else nil
    if H then
        M.P_HARGROVE = H
        POSA.sblocca()
        POSA.comincia(S.h)
    end
end
function M.inizia(k: any)
    K = k
    if Brindisi then
        Brindisi.inizia(k, M.base, Prompt)
    end
    Veicoli.serve.intro = { mia = e_nostro, trovata = ritrovata }
end
-- l'incontro in corso, da quando Hargrove e' al suo posto
M.nostro = e_nostro
function M.incontro(): any
    return S
end
function M.uscita(): boolean
    return uscita ~= nil
end
function M.esito(): string?
    local e = esito
    esito = nil
    return e
end
-- la Montagne passa al gioco: da qui non la si tocca piu'
function M.lascia_montagne()
    for i = #nostri, 1, -1 do
        local n = nostri[i]
        if n.nome == "Montagne" then
            table.remove(nostri, i)
            if ancora_sua(n) then
                lascia(n)
            end
        end
    end
end
function M.ferma(perche: string)
    zitta()
    if S then
        for _, f in { chiudi_menu, function() tasto(false, 0) end, POSA.sblocca } do
            pcall(f)
        end
    end
    if uscita then
        molla_auto() -- dopo l'incontro la Stanier resta
    end
    POSA.finisci()
    if Brindisi then
        Brindisi.ferma()
    end
    S, uscita, scena = nil, nil, nil -- l'esito resta: una risposta gia' data vale
    if casa then
        M.punti(nil)
    end
    annulla(perche, nil, true)
    sgombera()
end
-- allo scaricamento non ci sono altri giri: si fa tutto subito, persone prima delle auto
function M.subito()
    M.ferma("script scaricato")
    if Brindisi then
        Brindisi.subito()
    end
    for _, auto in { false, true } do
        for _, n in da_togliere do
            if (n.tipo == "auto") ~= auto or not ancora_sua(n) then
                continue
            end
            if auto and (guarda_guidata(n) or not auto_vuota(n.h)) then
                call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", n.h, false, true)
                lascia(n)
            else
                cancella(n)
            end
        end
    end
    da_togliere = {}
    lascia_modelli()
end

return M
