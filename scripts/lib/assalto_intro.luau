-- L'introduzione: attesa, contatto, incontro, auto, riposo. Arrivato alla Paradise Taxi
-- comincia il riposo; dopo 24 ore di gioco tocca a K.fine_riposo(). Le fasi dopo (base, prova, consegna) le aggiunge assalto_prova.luau, con M.attrezzi. Resta solo la Montagne in regalo, finche' Jason non la guida. La fase sta in K.D.intro, la scena e le auto in assalto_incontro.luau.
-- K (da assalto.luau): D, salva(), T(id), lingua(), manda(id, valori?), avviso(titolo, testo), obiettivo(id) (una volta per passo: vero se l'ha mostrato), percorso(punto), log(testo), fine_riposo(),
-- e se c'e' voce(id | nil): comincia o si interrompe una battuta (per l'audio futuro).
-- D.intro = { fase, rif, msg, reg0, guidata, vet, rip, ora }: rip = minuti di gioco gia' riposati, ora = l'ultima letta (vedi adesso);
-- rif e guidata (la Montagne) valgono 1 o niente, reg0 non si usa piu', msg = messaggi di Hargrove gia' mandati
local GameUI = require("game_ui")
local Incontro: any = require("assalto_incontro")
local base = Incontro.base
local call, chiedi, numero, esiste = base.call, base.chiedi, base.numero, base.esiste
local pos, dist, lontano_da = base.pos, base.dist, base.lontano_da

local M: any = {}
local K: any = nil
local Veicoli = require("assalto_veicoli")
local X: any = {} -- M.attrezzi: quello che usa assalto_prova. X.altro = lui, se c'e'
M.attrezzi = X
local okQ, Quiete = pcall(require, "assalto_quiete") -- senza, Hargrove arriva anche in mezzo a una rissa
X.quiete = if okQ and type(Quiete) == "table" then Quiete else nil
Incontro.quiete = X.quiete

local BANDIERA = "0xD0D3FDB70A5FEE95" -- MISC::_CONDITION_IS_ACTIVE
local STORIA_AVANTI, CONTROLLO = 0xA78E2E2A, 0x12345678 -- "Welcome to Vice City" finita; il controllo non esiste e deve dire falso
local JASON, CORPO_JASON = 0x072B3FF4, "0xFBF1DAE41545B75D" -- vise-validate: model-hash
local LONTANO = Incontro.CERTO -- metri: piu' lontano si crea solo dove il terreno si legge davvero (terreno_li). Sul tetto e' il limite
local REGALO_DA = 120 -- la Montagne: a 120 m ha funzionato in gioco; da piu' lontano potrebbe cadere nel terreno non ancora caricato
local PRIMO, SECONDO = 15 * 60, 30 * 60 -- secondi di gioco effettivo prima dei due promemoria
local RIPOSO = 24 * 60 -- minuti di gioco dall'arrivo alla Paradise Taxi
local ICONA, MISSIONE = "unita_assalto_hargrove", vise.joaat("BLIP_STYLE_MISSION")

local R: any = {} -- tutto quello che non si salva; si azzera a ogni partita caricata
local errori, spento = 0, false
local icona: number?, icona_prove = nil, 0

local function scrivi(t: string)
    K.log("intro: " .. t)
end
local function azzera()
    R = { giro = 0.5, pausa = 0, prove = 0, grazia = 0, dubbio = 0, muto = 0, flag_t = 0, flag_no = 0, tempo = 0, attesa = 0, no = 0, ora_t = 0, ora_no = 0 }
end
azzera()

---------------------------------------------------------------- segno sulla mappa

-- la ricetta e' quella dell'icona della base in assalto.luau: finche' il disegno non e' pronto resta lo stile delle missioni
local function stile(): number
    local mappa = (GameUI :: any).map
    if not icona and icona_prove < 6 and type(mappa) == "table" and mappa.sprite and mappa.style then
        icona_prove += 1
        local ok, disegno, perche = pcall(mappa.sprite, ICONA, { image = "assalto/hargrove.png", frame = "none" })
        if ok and disegno then
            local s
            ok, s, perche = pcall(mappa.style, ICONA, { parent = vise.joaat("BLIP_STYLE_SAFEHOUSE"), sprite = disegno, size = 1.25 })
            icona = if ok and s then s else nil
        end
        if not icona and icona_prove == 6 then
            scrivi("icona di Hargrove non riuscita, resta lo stile missione: " .. tostring(perche or disegno))
        end
    end
    return icona or MISSIONE
end
-- segno: { id, x, y, z, nome, stile, icona, t }
local function metti_segno(s: any)
    s.t = 0
    s.stile = if s.icona then stile() else nil
    local ok, id, err = pcall(GameUI.blip, { coords = { s.x, s.y, s.z }, text = s.nome, style = s.stile } :: any)
    s.id = if ok and type(id) == "number" then id else nil
    if not s.id and not s.detto then
        s.detto = true
        scrivi("segno sulla mappa non messo, " .. tostring(if ok then err else id))
    end
end
local function segno_vivo(s: any): boolean? -- nil: non si legge
    if not s.id then
        return false
    end
    local ok, x, y = call("MAP::GET_BLIP_COORDS", "i32->v3", s.id)
    if not ok then
        return nil
    end
    return type(x) == "number" and type(y) == "number" and dist(x, y, s.x, s.y) < 2 -- il numero potrebbe essere passato a un altro
end
local function via_segno()
    local s = R.segno
    R.segno = nil
    if s and segno_vivo(s) then
        pcall(GameUI.remove_blip, s.id)
    end
end
local function segna(q: any, nome: string, con_icona: boolean)
    if not R.segno then
        R.segno = { x = q.x, y = q.y, z = q.z, nome = nome, icona = con_icona }
        metti_segno(R.segno)
    end
end
-- ogni 5 secondi: il gioco toglie i segni quando carica una partita, e l'icona puo' essere pronta dopo
local function segno_passo(dt: number)
    local s = R.segno
    if not s then
        return
    end
    s.t += dt
    if s.t >= 5 then
        s.t = 0
        local vivo = segno_vivo(s)
        if vivo == false or (vivo and s.icona and stile() ~= s.stile) then
            if vivo then
                pcall(GameUI.remove_blip, s.id)
            end
            metti_segno(s)
        end
    end
end

---------------------------------------------------------------- si puo'?

local function missione(): boolean?
    local ok, m = pcall(function()
        return (vise :: any).gameui.mission_flag()
    end)
    return if ok and type(m) == "boolean" then m else nil
end
-- motivo, e se e' certo. Non leggibile vale "in missione"
local function vietato(p: string?): (string?, boolean)
    if not p then
        return "personaggio non trovato", false
    end
    local m = missione()
    if m == nil then
        return "non leggo se e' in missione", false
    elseif m then
        return "missione", true
    elseif chiedi("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b") then
        return "filmato", true
    end
    local morto = chiedi("ENTITY::IS_ENTITY_DEAD", "h->b", p)
    if morto ~= false then
        return "Jason a terra", morto == true
    end
    return nil, false
end
local function e_jason(p: string): boolean?
    local ok, pc = call("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX", "h->h", p)
    local n = if ok and base.valido(pc) then numero("PERSCHAR::_GET_PERSCHAR_INFO_HASH", "h->i32", pc) else nil
    if n and n ~= 0 then
        return n % 4294967296 == JASON
    end
    local m = base.modello(p)
    return if m == CORPO_JASON then true elseif m == "?" then nil else false
end
-- toglie la scena, il segno e l'auto mai guidata. La fase resta
local function togli(perche: string)
    if R.tolto ~= perche then
        R.tolto = perche
        scrivi("mi fermo: " .. perche)
    end
    Incontro.ferma(perche)
    if X.altro then
        X.altro.ferma()
    end
    if X.incarichi then
        X.incarichi.ferma()
    end
    via_segno()
    R.creo, R.mostrato = nil, nil
end
-- due volte al secondo. true = si lavora
local function permesso(p: string?, dt: number): boolean
    local no, certo = vietato(p)
    if no then
        R.dubbio += dt
        if certo or R.dubbio >= 3 then -- una lettura mancata si sopporta per 3 secondi
            togli(no)
            R.grazia = 5
        end
        return false
    end
    R.dubbio = 0
    local j = e_jason(p :: string)
    if j == nil then
        R.muto += dt
        if R.muto > 5 then
            togli("non leggo chi e' il personaggio")
            return false
        end
        j = R.jason -- per un attimo vale l'ultimo noto
    else
        R.muto = 0
        if R.jason ~= j and R.jason_forse ~= j then -- due letture uguali: una sola potrebbe essere sbagliata
            R.jason_forse = j
            return false
        end
        R.jason, R.jason_forse = j, nil
    end
    if j ~= true then
        if j == false then
            togli("non e' Jason")
        end
        return false
    end
    if R.grazia > 0 then
        R.grazia -= dt
        return false
    end
    R.tolto = nil
    return true
end

---------------------------------------------------------------- fasi

-- i tentativi falliti si contano per fase (contatto e incontro sono la stessa) e si azzerano solo andando avanti davvero
local function riuscito()
    R.prove, R.aiuto = 0, nil
end
function X.nuovo_passo()
    if K.D.visti then
        table.clear(K.D.visti)
    end
end
local function vai(f: string, perche: string?)
    local prima = K.D.intro.fase
    if f ~= prima and not (f == "incontro" or (f == "contatto" and prima == "incontro")) then
        riuscito()
    end
    if f ~= "incontro" and prima ~= "incontro" or f == "auto" then -- un passo nuovo: i suoi obiettivi si possono mostrare
        X.nuovo_passo()
    end
    K.D.intro.fase = f
    R.pausa, R.creo, R.mostrato = 0, nil, nil
    scrivi("fase " .. f .. (if perche then ", " .. perche else ""))
    if f ~= "incontro" then -- l'incontro in corso non si salva: si ricomincia da contatto
        K.salva()
    end
end
local function fallita()
    R.prove += 1
    R.pausa = if R.prove >= 3 then 60 else 5
    if R.prove >= 3 then
        R.aiuto = R.aiuto or "f4_avanti"
    end
end
local FASI: { [string]: (any, string, number) -> () } = {}
local function primo_messaggio()
    K.manda("msg_primo")
    K.D.intro.msg = 1
    vai("contatto")
    R.pausa, R.spiega = 2, 0 -- il segno arriva 2 secondi dopo il messaggio
end
function FASI.attesa(_I, _p, dt)
    R.flag_t -= dt
    if R.flag_t > 0 then
        return
    end
    R.flag_t = 10
    local avanti, controllo = chiedi(BANDIERA, "u32->b", STORIA_AVANTI), chiedi(BANDIERA, "u32->b", CONTROLLO)
    if avanti == nil or controllo ~= false then
        R.vista = nil
        R.flag_no += 1
        if R.flag_no == 3 then
            R.aiuto = "sys_domanda"
            scrivi("la storia non si legge")
        end
        return
    end
    R.flag_no, R.aiuto = 0, nil
    if avanti and R.vista then
        primo_messaggio()
        return
    end
    R.vista = avanti
    if avanti then
        R.flag_t = 2
    end
end

local function hargrove_lontano(p: string): number
    return lontano_da(p, Incontro.P_HARGROVE.x, Incontro.P_HARGROVE.y)
end
-- per il segno: da un altro piano, o dalla strada sotto, Hargrove non si vede anche se in pianta e' vicino
local function per_il_segno(p: string): number
    local da = hargrove_lontano(p)
    return if Incontro.dislivello(p, Incontro.P_HARGROVE.z) > Incontro.PIANO then math.max(da, 60) else da
end
local function segno_incontro(da: number, H: any?)
    if da < 25 then -- da qui lo si vede: niente segno
        via_segno()
    elseif da > 55 or not Incontro.incontro() then
        segna(H or Incontro.P_HARGROVE, K.T("map_titolo") .. " - " .. K.T("map_solo"), true)
    end
end
-- i messaggi che arrivano dopo un po'
local function promemoria(I: any, dt: number)
    if I.rif or R.creo then
        return
    end
    I.msg = I.msg or 1
    R.tempo += dt
    if (I.msg == 1 and R.tempo >= PRIMO) or (I.msg == 2 and R.tempo >= SECONDO) then
        K.manda(if I.msg == 1 then "msg_ricorda" else "msg_ricorda_2")
        I.msg += 1
        R.tempo = 0
        K.salva()
    end
end
local function scrive_dopo(dt: number)
    if R.scrive then
        R.scrive -= dt
        if R.scrive <= 0 then
            R.scrive = nil
            K.manda("msg_rifiuto")
        end
    end
end
-- la telecamera guarda verso quel punto? Se non si legge, si'
local function in_vista(p: string, q: any): boolean
    local ok, cx, cy = call("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
    local x, y = pos(p)
    if not ok or type(cx) ~= "number" or not x then
        return true
    end
    local dx, dy, ax, ay = x - cx, y - cy, q.x - x, q.y - y
    local l = math.sqrt(dx * dx + dy * dy)
    return l < 0.5 or (dx * ax + dy * ay) / (l * math.max(0.01, math.sqrt(ax * ax + ay * ay))) > 0.3
end
-- Su un tetto: solo se il gioco ha gia' caricato il pavimento sotto i suoi piedi (se no cadrebbe), e non davanti agli occhi di Jason se si puo'.
-- Se quel pavimento non si legge, o si legge un'altra quota, basta che Jason ci stia in piedi accanto. R.suolo = l'ultima quota letta.
-- Da sotto non lo vede nessuno; arrivato in cima si aspetta che guardi altrove, al massimo 10 secondi
local suolo, normale = buffer.create(16), buffer.create(16)
local function tetto(p: string, dt: number, H: any, da: number): boolean
    local ok, c_e = call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "v3,buf,buf->b", H.x, H.y, H.z + 0.5, suolo, normale)
    R.suolo = if ok and c_e == true then buffer.readf32(suolo, 0) else nil
    if Incontro.dislivello(p, H.z) > Incontro.SOTTO then
        R.piano = nil
    elseif da <= 5 and Incontro.dislivello(p, H.z) <= 0.8 and chiedi("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false) == false then
        R.piano = true
    end
    if not R.piano and (R.suolo == nil or math.abs(H.z - 1 - R.suolo) > 0.8) then
        if not R.senza_tetto then
            R.senza_tetto = true
            scrivi("il tetto non e' ancora caricato: aspetto a creare Hargrove")
        end
        return false
    end
    R.senza_tetto = nil
    if Incontro.dislivello(p, H.z) > Incontro.SOTTO then
        return Veicoli.affidabile() -- da sotto l'elenco dei vicini non arriva: si crea quando sale
    end
    R.occhi = (R.occhi or 0) + dt
    if (da >= 12 and not in_vista(p, H)) or R.occhi >= 10 then
        R.occhi = nil
        return Veicoli.affidabile() or da <= Veicoli.VICINO - 2
    end
    return false
end
-- Da lontano: il terreno di quel punto e' caricato, ed e' quello atteso? Se non lo e' lo si chiede, e si riguarda al giro dopo
local function terreno_li(q: any, atteso: number): boolean
    call("STREAMING::REQUEST_COLLISION_AT_COORD", "v3->", q.x, q.y, q.z)
    local ok, c_e = call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "v3,buf,buf->b", q.x, q.y, atteso + 1.5, suolo, normale)
    return ok and c_e == true and math.abs(buffer.readf32(suolo, 0) - atteso) <= 1.5
end
-- Jason e' vicino ai due punti ed e' notte: crea(senza) la scena, mai davanti ai suoi occhi. Vale anche per gli incontri di promozione (V = nil: senza auto).
-- prova = a qualunque ora. ore = { dalle, alle, avviso = testo fuori orario } di quel posto, se non sono le solite
local ORE = { 21, 5 }
local function e_ora(ora: number, ore: any?): boolean
    local da, a = (ore or ORE)[1], (ore or ORE)[2]
    return if da > a then ora >= da or ora < a else ora >= da and ora < a
end
local function avvicina(p: string, dt: number, H: any, V: any, crea: (boolean) -> (), alto: boolean?, prova: boolean?, ore: any?)
    local da = lontano_da(p, H.x, H.y)
    local entro, fuori = if alto then LONTANO else Incontro.DA, Incontro.fuori(alto)
    if da > LONTANO + 30 then
        R.giorno = nil
    end
    if da > fuori then
        R.terra, R.senza_terra, Incontro.da_vicino = nil, nil, nil
        if X.quiete then
            X.quiete.lontano()
        end
    end
    -- vicino a uno dei due, e mai troppo lontano dall'altro: tra loro ci sono 41 metri
    local auto = if V then lontano_da(p, V.x, V.y) else da
    -- da poco prima di DA si guarda gia' intorno e si chiede il terreno: a DA si puo' creare subito
    if math.min(da, auto) > (if alto then entro else fuori) or da > fuori or auto > fuori + 45 or not Incontro.libero() then
        return
    elseif Incontro.stelle then -- anche dopo le stelle si aspetta la calma
        if X.quiete then
            X.quiete.aspetta(p, dt, H, da, true, alto)
        end
        return
    elseif R.pausa > 0 and not prova then
        if X.quiete then
            X.quiete.passanti(p, H, dt, da)
        end
        return
    end
    local ora = numero("CLOCK::GET_CLOCK_HOURS", "->i32") -- si legge e basta; se non si legge non si crea
    if not ora and not prova then
        return
    elseif not prova and not e_ora(ora :: number, ore) then
        if not R.giorno and math.min(da, auto) <= LONTANO then
            R.giorno = true
            K.obiettivo(if ore then ore.avviso else "ob_giorno")
        end
        return
    elseif X.quiete and X.quiete.aspetta(p, dt, H, da, false, alto) then
        return
    end
    if Veicoli.sospesa("intro", "Hargrove", H) then -- mai due: si ritrova o si dimentica quando Jason e' vicino
        return
    end
    if alto then
        if tetto(p, dt, H, da) then
            scrivi(string.format("creo la scena sul tetto: Jason a %.0f m, %.0f m di dislivello", da, Incontro.dislivello(p, H.z)))
            crea(true)
        end
        return
    end
    if math.min(da, auto) > LONTANO or math.max(da, auto) > LONTANO + 30 then
        -- prima che Jason possa vederla: solo se il terreno dei due punti si legge due volte di fila. Se no si riprova, e da LONTANO in poi vale la regola di sempre
        local sola = if V then Veicoli.sospesa("intro", "Stanier", V) else nil
        if Incontro.da_vicino or not Veicoli.affidabile() or (sola and not sola.h) then
            return
        elseif not terreno_li(H, H.z - 1) or (V and not terreno_li(V, V.z - Incontro.SOPRA)) then
            R.terra = nil
            if not R.senza_terra then
                R.senza_terra = true
                scrivi(string.format("Jason a %.0f m, il terreno dell'incontro non e' ancora caricato: aspetto", da))
            end
            return
        end
        R.terra = (R.terra or 0) + 1
        if R.terra < 2 or math.min(da, auto) > entro or auto > fuori then
            return
        end
    end
    R.terra, R.senza_terra, Incontro.da_vicino = nil, nil, nil
    local senza = false
    if not Veicoli.affidabile() then -- quello che si crea si vede solo tra i vicini: da vicino, e mai davanti agli occhi
        if da > Veicoli.VICINO - 2 then
            return
        elseif da < 20 or in_vista(p, H) then
            R.occhi = (R.occhi or 0) + dt
            if R.occhi >= 60 and not prova then
                R.aiuto = R.aiuto or "f4_avanti"
            end
            return
        end
        senza = not V or auto > Veicoli.VICINO - 2 or in_vista(p, V)
    end
    scrivi(string.format("creo la scena: Jason a %.0f m da Hargrove, %.0f m dalla Stanier", da, auto))
    crea(senza)
end
function FASI.contatto(I, p, dt)
    R.pausa -= dt
    scrive_dopo(dt)
    promemoria(I, dt)
    local da = hargrove_lontano(p)
    if R.calma then -- ha sparato o colpito: Hargrove torna solo dopo che Jason si e' allontanato
        if Incontro.uscita() or da <= Incontro.fuori(false) then
            return
        end
        R.calma = nil
    end
    if R.creo then
        if Incontro.occupato() then
            segno_incontro(per_il_segno(p))
            return
        end
        R.creo = nil
        if Incontro.incontro() then
            vai("incontro")
        elseif da > LONTANO then -- da lontano non conta: si riprova da vicino
            R.pausa = 5
        else
            fallita()
        end
        return
    end
    if R.pausa > 0 and not R.mostrato then
        return
    end
    segno_incontro(per_il_segno(p))
    if R.spiega == 0 then -- la prima volta: cos'e' il segno, e l'obiettivo quando l'avviso e' finito
        R.spiega, R.mostrato = 7.5, true
        K.avviso(K.T("map_titolo"), K.T("map_testo"))
    elseif not R.mostrato then
        R.mostrato = true
        if not R.spiega then
            K.obiettivo("ob_incontro")
        end
    end
    if R.spiega then
        R.spiega -= dt
        if R.spiega > 0 then
            return
        end
        R.spiega = nil
        K.obiettivo("ob_incontro")
    end
    avvicina(p, dt, Incontro.P_HARGROVE, Incontro.P_STANIER, function(senza: boolean)
        R.creo = true
        Incontro.crea_scena(p, I.rif ~= nil, senza)
    end)
    if X.quiete and X.quiete.troppo() then -- qualcuno continua a battersi li': "Vai avanti" in F4
        R.aiuto = R.aiuto or "f4_avanti"
    end
end
function FASI.incontro(I, p, dt)
    scrive_dopo(dt)
    local e = Incontro.esito()
    if e == "accettato" then
        via_segno()
        vai("auto")
    elseif e == "rifiutato" then
        riuscito()
        if not I.rif then
            I.rif, R.scrive = 1, 4
            K.salva()
        end
    elseif e or not Incontro.incontro() then -- lontano, colpo, perso
        vai("contatto", "incontro finito: " .. (e or "scena tolta"))
        R.calma = if e == "colpo" then true else nil
        if e == "perso" and not Incontro.da_vicino then
            fallita()
            R.mostrato = true
        end
    else
        segno_incontro(per_il_segno(p))
        if Incontro.menu_errore then
            Incontro.menu_errore = nil
            fallita()
        end
    end
end

local function arrivato()
    via_segno()
    K.manda("gui_benvenuto") -- resta in coda e si salva con la fase: arriva una volta sola
    K.D.intro.rip, K.D.intro.ora = nil, nil
    R.ora_t = 0
    vai("riposo", "arrivato alla Paradise Taxi")
end
function FASI.auto(_I, p, _dt) -- con la Montagne o senza: arrivare basta
    if not R.mostrato then -- l'icona sulla mappa la mette assalto.luau, e resta. Il percorso solo questa volta
        R.mostrato = true
        if K.obiettivo("ob_taxi") and K.percorso then
            K.percorso(Incontro.P_MONTAGNE)
        end
    end
    if lontano_da(p, Incontro.P_MONTAGNE.x, Incontro.P_MONTAGNE.y) <= 30 then
        arrivato()
    end
end

---------------------------------------------------------------- riposo

-- L'ora di gioco in un numero: mese * 44640 + minuti dall'inizio del mese. Si legge e basta. Provati in gioco giorno, ore e minuti;
-- mese e anno no: servono solo a dire quale mese viene dopo, da 0 o da 1 e' uguale, e se mancano il mese vale 0
local MESE = 31 * 24 * 60
local function adesso(): number?
    local g, h, m = numero("CLOCK::GET_CLOCK_DAY_OF_MONTH", "->i32"), numero("CLOCK::GET_CLOCK_HOURS", "->i32"), numero("CLOCK::GET_CLOCK_MINUTES", "->i32")
    if not g or not h or not m or g < 1 or g > 31 or h < 0 or h > 23 or m < 0 or m > 59 then
        return nil
    end
    local mese, anno = numero("CLOCK::GET_CLOCK_MONTH", "->i32"), numero("CLOCK::GET_CLOCK_YEAR", "->i32")
    local quale = if mese and anno and mese >= 0 and mese <= 12 and anno > 0 and anno < 10000 then anno * 12 + mese else 0
    return quale * MESE + (g - 1) * 1440 + h * 60 + m
end
-- minuti passati da a a b, mai piu' di quelli veri: non si sa quanto e' lungo il mese, quindi 28 giorni. Tornato indietro = 0
local function passati(a: number, b: number): number
    local mesi, da, fino = b // MESE - a // MESE, a % MESE, b % MESE
    if a < MESE or b < MESE then -- mese non letto: dalla fine all'inizio e' quello dopo
        mesi = if da >= 27 * 1440 and fino < 4 * 1440 then 1 elseif fino >= 27 * 1440 and da < 4 * 1440 then -1 else 0
    end
    if mesi > 0 then
        return math.max(mesi * 28 * 1440 + fino - da, 1440 - da % 1440 + fino)
    end
    return if mesi == 0 then math.max(0, fino - da) else 0
end
local function data(t: number): string
    local m = t % MESE
    return string.format("giorno %d, %02d:%02d", m // 1440 + 1, m % 1440 // 60, m % 60)
end
-- conta le ore di gioco in I.rip, ogni 2 secondi. true = ne sono passate abbastanza
local function conta(I: any, dt: number, quanto: number): boolean
    R.ora_t -= dt
    if R.ora_t > 0 then
        return false
    end
    R.ora_t = 2
    local nome = I.fase
    local t = adesso()
    if t then
        R.ora_no, R.aiuto = 0, nil
        if not I.ora then
            I.rip, I.ora = 0, t
            scrivi((if nome == "riposo" then "riposo cominciato: " else nome .. ", attesa cominciata: ") .. data(t))
            K.salva()
        else
            local prima, ore = I.ora, I.rip // 60
            I.rip += passati(prima, t)
            I.ora = t
            if I.rip // 60 ~= ore then -- ogni ora di gioco; dopo un caricamento il resto si riconta da I.ora
                K.salva()
            elseif t < prima and passati(prima, t) == 0 then
                scrivi(string.format("orologio indietro: da %s a %s, restano validi %d minuti", data(prima), data(t), I.rip))
                K.salva()
            end
        end
    else
        R.ora_no += 1
        if R.ora_no == 5 then
            R.aiuto = "f4_avanti"
            scrivi(nome .. ": l'ora di gioco non si legge")
        end
    end
    return t ~= nil and I.rip >= quanto
end
-- illeggibili per 5 volte = nessuna stella: se no il riposo non finirebbe mai
local function senza_stelle(p: string): boolean
    local stelle = numero("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", p)
    if stelle then
        R.stelle_no = 0
        return stelle == 0
    end
    R.stelle_no = (R.stelle_no or 0) + 1
    if R.stelle_no == 5 then
        scrivi("riposo: le stelle non si leggono, vado avanti")
    end
    return R.stelle_no >= 5
end
function FASI.riposo(I, p, dt)
    if (conta(I, dt, RIPOSO) or R.salta) and senza_stelle(p) then
        local t = adesso()
        scrivi(string.format("riposo finito: %s, %d minuti%s", if t then data(t) else "ora illeggibile", I.rip or 0, if R.salta then ", saltato da F4" else ""))
        R.salta, I.rip, I.ora = nil, nil, nil
        riuscito()
        K.fine_riposo()
    end
end

---------------------------------------------------------------- la Montagne: un regalo, non un passo

-- aspetta davanti alla serranda da quando Jason accetta, anche a introduzione finita, finche' non la guida una volta. Da li' e' sua
local REGALO = { auto = true, riposo = true, base = true, prova = true, consegna = true, attivo = true }
local function regalo_aspetta(I: any): boolean
    return I ~= nil and REGALO[I.fase] == true and I.guidata ~= 1 and I.vet ~= 1
end
local function distrutta(h: string): boolean
    return chiedi("ENTITY::IS_ENTITY_DEAD", "h->b", h) == true
end
local function regalo(I: any, p: string, dt: number)
    local P = Incontro.P_MONTAGNE
    R.attesa -= dt
    local n = Incontro.di("Montagne")
    if n and distrutta(n.h) then
        scrivi("Montagne distrutta prima di guidarla: un'altra tra un po'")
        Incontro.lascia_montagne()
        R.sua, R.creo, R.attesa = nil, nil, 120
        return
    end
    R.sua = if n then n.h else R.sua -- si ricorda anche dopo averla lasciata al gioco: mai due
    if R.sua and not (esiste(R.sua) and base.modello(R.sua) == Incontro.MODELLO and not distrutta(R.sua)) then
        R.sua = nil
    end
    if R.sua then
        local ok, chi = call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", R.sua, -1)
        if ok and chi == p then
            I.guidata, R.sua = 1, nil
            scrivi("Montagne guidata: da adesso e' di Jason")
            Incontro.lascia_montagne()
            K.salva()
            return
        end
    end
    if Incontro.occupato() then
        return
    end
    local da = lontano_da(p, P.x, P.y)
    if n then
        R.creo, R.no = nil, 0
        if da > 200 and da < math.huge then
            Incontro.ferma("Montagne mai guidata, Jason lontano")
        end
        return
    elseif R.sua and lontano_da(R.sua, P.x, P.y) >= 1 then -- spostata senza guidarla: finche' c'e', e' quella
        return
    elseif R.creo then
        R.creo = nil
        R.no += 1
        R.attesa = if R.no >= 3 then 60 else 5
        return
    elseif da > REGALO_DA then
        R.no = 0
        return
    elseif R.attesa > 0 or not Incontro.libero() then
        return
    end
    local prima = Veicoli.sospesa("intro", "Montagne")
    if prima then -- mai due: si adotta quando si ritrova
        if prima.h then
            R.creo = true
            Incontro.crea_montagne()
        end
        return
    end
    local rimasta = R.sua ~= nil
    if da < 60 and not rimasta and not R.cercata then -- dopo un caricamento puo' essere ancora al suo posto
        R.cercata = true
        for _, h in base.vicini(p, "auto") or {} do
            rimasta = rimasta or (base.modello(h) == Incontro.MODELLO and lontano_da(h, P.x, P.y) < 1)
        end
    end
    local lontana = if Veicoli.affidabile() then da >= 90 or (da >= 60 and not in_vista(p, P))
        else da >= 25 and da <= Veicoli.VICINO - 2 and not in_vista(p, P) -- si vede solo tra i vicini
    if rimasta or lontana then -- mai davanti agli occhi di Jason
        R.creo = true
        Incontro.crea_montagne()
    end
end

---------------------------------------------------------------- per assalto.luau

X.Incontro, X.FASI, X.vai, X.segna, X.via_segno, X.conta, X.adesso, X.passati = Incontro, FASI, vai, segna, via_segno, conta, adesso, passati
X.segno_passo, X.segno_incontro, X.avvicina = segno_passo, segno_incontro, avvicina
X.vietato, X.e_jason, X.e_ora = vietato, e_jason, e_ora
function X.R(): any
    return R
end

local function giro(dt: number)
    local I = K.D.intro
    local f = if I and not (I.fase == "attivo" and I.vet == 1) then FASI[I.fase] else nil -- attivo = gli incarichi; chi usava gia' la mod no
    local prova = false
    if not f and not prova and not regalo_aspetta(I) and Incontro.riposo() and not R.segno then
        return
    end
    local p = base.me()
    R.giro += dt
    if R.giro >= 0.5 then
        local d = R.giro
        R.giro = 0
        if X.altro and p then
            X.altro.guarda(p)
        end
        if X.incarichi and p then
            X.incarichi.guarda(p)
        end
        R.si = permesso(p, d)
        if not prova and not f then
            via_segno()
        end
        if f and R.si and p and not prova then
            if I.fase == "contatto" or I.fase == "incontro" then -- la polizia conta solo per l'incontro
                Incontro.stelle = (numero("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", p) or 0) > 0
            end
            if I.fase ~= "attivo" then -- li' il segno e' degli incontri di promozione
                segno_passo(d)
            elseif not K.D.prom.att then
                via_segno()
            end
            f(I, p, d)
        end
        if R.si and p and not prova and regalo_aspetta(I) and not (X.promozioni and X.promozioni.aperta()) then
            regalo(I, p, d)
        end
    end
    if p and not Incontro.riposo() then
        Incontro.passo(p, dt, not R.si)
    end
end
local function leggi_fase()
    local I = K.D.intro
    if I and I.fase == "incontro" then -- la scena non c'e' piu'
        I.fase = "contatto"
    elseif I and I.fase == "registra" then -- partite di prima: era gia' salito sulla Montagne. Il benvenuto quando arriva alla Paradise Taxi
        I.fase, I.guidata, I.reg0 = "auto", 1, nil
    elseif I and I.reg0 then
        if I.fase ~= "auto" then -- in auto la Montagne potrebbe essere sparita prima che la guidasse: il regalo aspetta ancora
            I.guidata = 1
        end
        I.reg0 = nil
    end
end
function M.inizia(k: any)
    K = k
    Incontro.inizia(k)
    if X.quiete then
        X.quiete.inizia(k, base, Incontro.nostro, in_vista)
    end
    Incontro.in_vista = in_vista
    leggi_fase()
end
function M.passo(dt: number)
    if spento then
        return
    end
    local ok, err = pcall(giro, dt)
    if not ok then
        errori += 1
        scrivi("errore " .. errori .. ": " .. tostring(err))
        pcall(togli, "errore")
        leggi_fase()
        R.grazia = 5
        if errori >= 5 then
            spento = true
            pcall(Incontro.subito) -- non ci sono altri giri
            scrivi("spenta dopo 5 errori, fino alla prossima partita")
        end
    end
end
-- un'altra partita caricata (Stato.passo), oppure "Ricomincia da zero": si butta tutto e si rilegge la fase
function M.ricomincia()
    pcall(togli, "partita cambiata")
    Incontro.esito()
    azzera()
    if X.quiete then
        X.quiete.lontano()
    end
    errori, spento = 0, false
    leggi_fase()
end
-- si e' spenta per troppi errori: niente incarichi, l'elenco dei covi torna aperto
function M.spenta(): boolean
    return spento
end
function M.scarica(motivo: string?)
    if motivo == "shutdown" then
        return
    end
    pcall(via_segno)
    if X.altro then
        pcall(X.altro.ferma)
    end
    pcall(Incontro.subito)
    local mappa = (GameUI :: any).map
    if type(mappa) == "table" and icona_prove > 0 then -- prima il segno, poi lo stile, poi il disegno
        pcall(mappa.remove_style, ICONA)
        pcall(mappa.remove_sprite, ICONA)
        icona, icona_prove = nil, 0
    end
end
-- cosa serve dal giocatore in F4: nil, "sys_domanda" (si' o no) o "f4_avanti"
function M.aiuto(): string?
    return R.aiuto
end
-- la risposta a M.aiuto()
function M.avanti()
    local I = K.D.intro
    if not I or not R.aiuto then
        return
    end
    R.aiuto = nil
    if I.fase == "attesa" then
        primo_messaggio()
    elseif I.fase == "contatto" or I.fase == "incontro" then -- l'incontro non riesce: come se avesse accettato
        Incontro.ferma("Vai avanti")
        Incontro.esito()
        via_segno()
        vai("auto")
    elseif I.fase == "riposo" then -- al prossimo giro in cui si puo'
        R.salta, R.ora_t = true, 0
    elseif X.altro then
        X.altro.avanti()
    end
end

return M
