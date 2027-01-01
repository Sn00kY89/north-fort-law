--!strict
-- What must go back in time together with the game: pay due, items already paid, operations, cleared hideouts and the
-- operation waiting for its hand-in. It lives in the story save (vise.gameui.save_get / save_set), so loading an older
-- save brings back the loot AND the pay of that moment: the same bag is never paid twice.
-- Settings (language, places, your own hideouts) stay in vise.storage. If the story save can't be read, everything does.
--
-- Chiavi aggiunte dopo la 0.5.0 (chi legge AU1 salta quelle che non conosce, quindi la 0.5.0 apre ancora questi dati):
--   intro = fase:rif:msg:reg0:guidata:vet    D.intro = { fase, rif, msg, reg0, guidata, vet }: numeri o nil, mai false.
--                                            msg = promemoria, lo tiene l'introduzione; vet = 1: usava gia' la mod
--                                            guidata = 1: la Montagne e' di Jason; reg0 e la fase registra: solo partite di prima
--                                            :rip:ora in fondo solo durante il riposo o l'attesa dopo una prova andata male: minuti riposati e ultima ora letta
--   inc   = stato:covo:testo:covo|covo|covo  D.inc = { stato, covo, testo, ultimi = { ... } }
--                                            nel primo assalto (assalto_prova): stato = taxi, gente, tenuta, via, attesa
--   baule = oggetto:quantita',...            D.baule = { [oggetto] = quantita' }
--   opv   = valore                           D.opv
--   cons  = pct:tetto:dato:chiusa:chi        D.cons, il conto del baule (assalto_baule); vuoto = nil
--   busta = pronta:da dire                   D.busta, la parte di paga gia' nella busta: "paga" resta il totale, cosi' una versione vecchia
--                                            la paga lo stesso; D.busta_da = 1: Hargrove deve ancora dirlo
--   ripr  = oggetto:quantita',...            D.ripresi: gia' contati e poi ripresi, si possono rimettere
--   dub   = oggetto:quantita',...            D.dubbi: contati, ma forse rimasti a terra (assalto_baule)
--   fot   = covo                             D.foto: la borsa e' gia' stata letta per l'assalto a questo covo, ordinato da Hargrove
--   avz   = oggetto:quantita',...            D.avanzo: roba del covo rimasta addosso da un assalto ordinato finito male, vale nel prossimo
--   obv   = codice,...                     D.visti = { [codice] = true }: obiettivi gia' mostrati in questo passo, non si ripetono
--   quo   = giorno:dollari:visto:notti     D.quota (assalto_quota); vuoto = nil; gli ultimi due solo con l'orologio indietro
--   rin   = covo                           D.rinuncia: assalto ordinato annullato a mano (assalto_ordine)
--   mni   = oggetto:quantita',...            D.minimi (quantita' + 1): roba sua scesa sotto D.pagato durante l'assalto
--   vop   = 1                                D.op.vecchia: aperta prima della consegna nel baule, vale anche l'Impaler
--   ser   = 1                                D.op.sera: consegnata, ha gia' passato una mezzanotte aperta; alla prossima si chiude
--   cred  = chi:pct:pagata:covo            D.cred: operazione consegnata e chiusa, la sua roba si paga ancora fino al prossimo covo ripulito
--   las   = oggetto:quantita',...            D.lasciati: roba del covo vista uscire dalla tracolla e non tornata (in auto, a terra)
--   pos   = ok | suo:modello | x:modello   D.posto: il posto del taxi in officina. suo = ci ha lasciato la sua auto; x = non si sa di chi sia
--   vec   = oggetto:quantita',... | -       D.vecchi: roba gia' pagata che puo' stare ancora nel baule del taxi; - = niente; manca = non si sa (nil)
--   prm   = giorni:grado:incontro     D.prom = { g, gr, att } (assalto_incarichi, assalto_promozioni)
--   prv   = giorno                     D.prom.vis: il giorno in cui il posto era occupato e gli si e' detto di tornare (assalto_promozioni)
--   ctr   = detto:avvisato:frase         D.prom.fuori = 1: il primo ordine fuori dalla contea (ord_fuori_1) e' stato dato; D.prom.avv = 1: per questo ordine
--                                      l'avviso ai vicini e' partito; D.prom.ult = l'ultimo ctr_N usato (assalto_incarichi)
--   psu   = secondi                    D.prom.su: quanto Jason ha aspettato Hargrove al posto senza vederlo (assalto_promozioni)
--   pda   = ora di gioco                D.prom.dal: promosso, ma Hargrove non l'ha ancora detto; da qui si contano le ore (assalto_promozioni)
--   vst   = covo                       D.vista: nell'assalto a quel covo si e' vista refurtiva sua, e non e' ancora consegnata: "Niente da consegnare" avvisa
--   gir   = numero,numero,...            D.giro = { [nome del covo] = true }: ripuliti o trovati vuoti in questo giro (assalto_incarichi manda prima negli altri). Il
--                                      numero e' il posto nell'elenco COVI di assalto.luau: l'ordine di quell'elenco non si cambia piu'. Manca =
--                                      partita di prima, o non ci stava: si ricostruisce (semina)
--   frs   = lettera+ultima+"."+penultima,... D.prom.frasi = { [gruppo] = { ultima, penultima } }: le frasi a caso usate per ultime (assalto_frasi, assalto_messaggi)
--   chat  = non letti|id:giorno:minuti:covo:soldi,...|id:covo:soldi,... (:soldi solo se c'e')
--           D.chat (arrivati), D.chat_nuovi, D.chat_coda (non ancora arrivati). Solo il codice, mai il testo.
local M = {}
local Frasi = require("@/assalto_frasi")

-- NON CAMBIARE: e' la chiave con cui i dati stanno nella partita, non il nome mostrato (la mod ora si chiama CODENAME: NORTH FORT LAW).
-- Con un altro nome chi gioca gia' perde grado, paga e introduzione
local NOME = "Assault Unit"
local MAX = 4096 -- una pagina del salvataggio

local log: any = print
local partita: number? = nil -- la partita caricata adesso
local scrivibile = false
local sporco = false
local rifiuto: string? = nil
local muto: string? = nil -- ultimo motivo per cui la partita non risponde
local COPIA = "assalto_prima_intro" -- i dati dello script com'erano prima delle chiavi nuove, copiati una volta sola
M.CHAT_MAX = 40
M.covi = {} -- l'elenco COVI, lo mette assalto.luau
-- le fasi dell'introduzione, in ordine; una che non e' qui non si riconosce al caricamento
M.FASI = { "attesa", "contatto", "incontro", "auto", "registra", "riposo", "base", "prova", "consegna", "attivo" }
local intro_pronta = false
local PASSATI = "assalto_in_partita" -- i dati dello script sono gia' entrati in una partita: non si copiano nelle altre

local function cifra(s: any): string
    return (string.gsub(tostring(s), "[%%;=,:|]", function(c)
        return string.format("%%%02X", string.byte(c))
    end))
end
local function decifra(s: string): string
    return (string.gsub(s, "%%(%x%x)", function(h)
        return string.char(tonumber(h, 16) :: number)
    end))
end

local function numero(v: any): string -- true vale 1
    return if v == true then "1" elseif type(v) == "number" then string.format("%d", math.floor(v)) else ""
end

-- le quantita' per oggetto: "123:4,567:1"
local function pezzi(t: any): { string }
    local l = {}
    for k, q in t do
        if q > 0 then
            table.insert(l, k .. ":" .. q)
        end
    end
    table.sort(l)
    return l
end
local function leggi_pezzi(s: string): { [string]: number }
    local t = {}
    for k, q in string.gmatch(s, "(%d+):(%d+)") do
        t[k] = tonumber(q) :: number
    end
    return t
end

local function cifra_soldi(v: any): string
    return if v.soldi then ":" .. numero(v.soldi) else ""
end
-- i messaggi che stanno in "posto" byte: prima quelli non ancora arrivati, poi i piu' nuovi
local function scrivi_coda(D: any): string
    local attesa = {}
    for _, v in D.chat_coda do
        table.insert(attesa, cifra(v.id) .. ":" .. cifra(v.covo or "") .. cifra_soldi(v))
    end
    return table.concat(attesa, ",")
end
local function scrivi_chat(D: any, posto: number): string
    local coda = scrivi_coda(D)
    if #coda + 4 > posto then
        coda = ""
    end
    local l, lungo = {}, #coda + 4 -- "40||"
    for i = #D.chat, math.max(1, #D.chat - M.CHAT_MAX + 1), -1 do
        local v = D.chat[i]
        local riga = string.format("%s:%s:%s:%s", cifra(v.id), numero(v.g), numero(v.m), cifra(v.covo or "")) .. cifra_soldi(v)
        lungo += #riga + 1
        if lungo > posto then
            break
        end
        table.insert(l, 1, riga)
    end
    return math.min(D.chat_nuovi, #l) .. "|" .. table.concat(l, ",") .. "|" .. coda
end

local function leggi_chat(d: any, s: string)
    local nuovi, arrivati, coda = string.match(s, "^(%d+)|([^|]*)|([^|]*)$")
    if not nuovi then
        return
    end
    for id, g, m, covo, soldi in string.gmatch(arrivati, "([^,:]+):(%d*):(%d*):([^,:]*):?(%d*)") do
        table.insert(d.chat, { id = decifra(id), g = tonumber(g), m = tonumber(m), covo = if covo ~= "" then decifra(covo) else nil, soldi = tonumber(soldi) })
    end
    for id, covo, soldi in string.gmatch(coda, "([^,:]+):([^,:]*):?(%d*)") do
        table.insert(d.chat_coda, { id = decifra(id), covo = if covo ~= "" then decifra(covo) else nil, soldi = tonumber(soldi) })
    end
    d.chat_nuovi = math.min(tonumber(nuovi) :: number, #d.chat)
end

---------------------------------------------------------------- il giro dei covi

local function del_gioco(): { [string]: boolean }
    local t = {}
    for _, c in M.covi do
        t[c.nome] = true
    end
    return t
end
-- fatti tutti: si ricomincia, tenendo solo l'ultimo
local function chiudi_giro(D: any, ultimo: string?)
    for _, c in M.covi do
        if not c.via and not D.giro[c.nome] then
            return
        end
    end
    ultimo = ultimo or D.inc.ultimi[#D.inc.ultimi]
    D.giro = if ultimo and D.giro[ultimo] then { [ultimo] = true } else {}
    log("giro dei covi finito: si ricomincia")
end
-- un covo ripulito, ordinato o scelto dall'elenco. Quelli scoperti dal giocatore no
function M.nel_giro(D: any, nome: string)
    if del_gioco()[nome] then
        D.giro[nome] = true
        chiudi_giro(D, nome)
    end
end
-- partite di prima della chiave gir: quello che si sa. I covi chiusi, gli ultimi e quelli degli ordini nella chat; non quello ordinato adesso
local function semina(D: any)
    local mio, si = del_gioco(), {}
    for nome, v in D.fatti do
        if v.come == "ripulito" then
            si[nome] = true
        end
    end
    local fatto = si[D.inc.covo or ""]
    for _, nome in D.inc.ultimi do
        si[nome] = true
    end
    for _, v in D.chat do
        if v.covo and string.sub(v.id, 1, 4) == "ord_" then
            si[v.covo] = true
        end
    end
    if D.inc.covo and not fatto then
        si[D.inc.covo] = nil
    end
    local n = 0
    for nome in si do
        if mio[nome] then
            D.giro[nome] = true
        end
    end
    for _ in D.giro do
        n += 1
    end
    if n > 0 then
        log("giro dei covi: " .. n .. " gia' fatti, da quello che si ricorda")
    end
    chiudi_giro(D)
end
local function scrivi_giro(D: any): string
    local l = {}
    for i, c in M.covi do
        if D.giro[c.nome] then
            table.insert(l, tostring(i))
        end
    end
    return table.concat(l, ",")
end

local function scrivi_frasi(t: any): string
    local l = {}
    for gruppo, u in t or {} do
        if Frasi.SIGLE[gruppo] and u[1] then
            table.insert(l, Frasi.SIGLE[gruppo] .. u[1] .. (if u[2] then "." .. u[2] else ""))
        end
    end
    table.sort(l)
    return if #l > 0 then ";frs=" .. table.concat(l, ",") else ""
end
local function leggi_frasi(s: string): any
    local t: any = {}
    for gruppo, lettera in Frasi.SIGLE do
        local a, b = string.match("," .. s .. ",", "," .. lettera .. "(%d+)%.?(%d*),")
        if a then
            t[gruppo] = { tonumber(a), tonumber(b) }
        end
    end
    return if next(t) then t else nil
end

local function testa(D: any): string -- tutto tranne la chat
    local p, f = pezzi(D.pagato), {}
    for nome, v in D.fatti do
        table.insert(f, cifra(nome) .. ":" .. v.g .. ":" .. cifra(v.come))
    end
    local t = {}
    for chi in D.tenute do
        table.insert(t, cifra(chi))
    end
    table.sort(f)
    table.sort(t)
    local o = D.op
    local vecchio = string.format("AU1;ops=%d;paga=%d;giorni=%d;p=%s;f=%s;op=%s;tenuta=%s", D.ops, D.da_pagare, D.giorni, table.concat(p, ","),
        table.concat(f, ","), if o then string.format("%s:%s:%s:%s:%s", cifra(o.covo), cifra(o.chi or ""), tostring(o.pct or ""),
            tostring(o.pagata or ""), if o.consegnato then "1" else "0") else "", if #t > 0 then table.concat(t, ",") else "0")
    local i, c, ultimi = D.intro, D.inc, {}
    for _, nome in c.ultimi do
        table.insert(ultimi, cifra(nome))
    end
    local riposo = if i.rip then ":" .. numero(i.rip) .. ":" .. numero(i.ora) else ""
    local visti = {}
    for id in D.visti or {} do
        table.insert(visti, cifra(id))
    end
    table.sort(visti)
    local nuovo = string.format("%s;intro=%s:%s:%s:%s:%s:%s%s;inc=%s:%s:%s:%s;baule=%s;opv=%s;cons=%s;busta=%s:%s;ripr=%s;dub=%s;fot=%s;avz=%s;obv=%s;quo=%s;rin=%s;mni=%s;vop=%s;ser=%s;cred=%s;las=%s;pos=%s;vec=%s;prv=%s;prm=%s:%s:%s;psu=%s;ctr=%s:%s:%s;pda=%s;vst=%s%s%s;chat=", vecchio,
        cifra(i.fase), numero(i.rif), numero(i.msg), numero(i.reg0), numero(i.guidata), numero(i.vet), riposo,
        cifra(c.stato), cifra(c.covo or ""), cifra(c.testo or ""), table.concat(ultimi, "|"),
        table.concat(pezzi(D.baule), ","), numero(D.opv),
        if D.cons then string.format("%s:%s:%s:%s:%s", numero(D.cons.pct), numero(D.cons.tetto), numero(D.cons.dato), numero(D.cons.chiusa), cifra(D.cons.chi or "")) else "",
        numero(D.busta), numero(D.busta_da), table.concat(pezzi(D.ripresi), ","), table.concat(pezzi(D.dubbi), ","), cifra(D.foto or ""), table.concat(pezzi(D.avanzo or {}), ","),
        table.concat(visti, ","), if D.quota then numero(D.quota.g) .. ":" .. numero(D.quota.dovuti) .. (if D.quota.u then ":" .. numero(D.quota.u) .. ":" .. numero(D.quota.notti) else "") else "",
        cifra(D.rinuncia or ""), table.concat(pezzi(D.minimi or {}), ","), if o and o.vecchia then "1" else "", if o and o.sera then "1" else "",
        if D.cred then string.format("%s:%s:%s:%s", cifra(D.cred.chi or ""), numero(D.cred.pct), numero(D.cred.pagata), cifra(D.cred.covo)) else "",
        table.concat(pezzi(D.lasciati or {}), ","), cifra(D.posto or ""),
        if D.vecchi == nil then "" elseif next(D.vecchi) then table.concat(pezzi(D.vecchi), ",") else "-",
        numero(D.prom.vis), numero(D.prom.g), numero(D.prom.gr), numero(D.prom.att), numero(D.prom.su),
        numero(D.prom.fuori), numero(D.prom.avv), numero(D.prom.ult), numero(D.prom.dal), cifra(D.vista or ""), if D.giro then ";gir=" .. scrivi_giro(D) else "", scrivi_frasi(D.prom.frasi))
    return nuovo
end
-- Se non ci sta tutto, il gioco non salverebbe niente: si lascia fuori prima quello che conta meno. I messaggi vecchi li toglie gia' scrivi_chat.
-- Poi, in ordine: la roba pagata forse ancora nel taxi (si rilegge da li'), i covi chiusi da piu' tempo (si riaprono), il giro (si ricostruisce), i conti sulla borsa.
-- Mai: grado, soldi da ricevere, roba nel baule, fase, ordine, operazione. In memoria resta tutto
local TAGLI = { "giro", "dubbi", "minimi", "pagato", "ripresi", "lasciati", "avanzo" }
local tagliato = ""
function M.scrivi(D: any): string
    local posto = MAX - #";fine=1" - 4 - #scrivi_coda(D)
    local nuovo, detto = testa(D), ""
    if #nuovo > posto then
        local E, via = table.clone(D), {}
        if D.prom.frasi then -- al massimo una frase si ripete
            E.prom = table.clone(D.prom)
            E.prom.frasi = nil
            table.insert(via, "frasi")
            nuovo = testa(E)
        end
        if #nuovo > posto and D.vecchi and next(D.vecchi) and D.ops > 0 then
            E.vecchi = nil
            table.insert(via, "vecchi")
            nuovo = testa(E)
        end
        if #nuovo > posto then
            local l, n, meno = {}, 0, #nuovo - posto
            for nome, v in D.fatti do
                if nome ~= D.inc.covo and not (D.op and D.op.covo == nome) then
                    table.insert(l, { nome = nome, g = v.g, lungo = #cifra(nome) + #tostring(v.g) + #cifra(v.come) + 3 })
                end
            end
            table.sort(l, function(a, b)
                return if a.g ~= b.g then a.g < b.g else a.nome < b.nome
            end)
            E.fatti = table.clone(D.fatti)
            for _, v in l do
                if meno <= 0 then
                    break
                end
                E.fatti[v.nome] = nil
                n += 1
                meno -= v.lungo
            end
            table.insert(via, n .. " covi chiusi")
            nuovo = testa(E)
        end
        for _, k in TAGLI do
            if #nuovo <= posto then
                break
            end
            if next(D[k] or {}) then
                E[k] = if k == "giro" then nil else {}
                table.insert(via, k)
                nuovo = testa(E)
            end
        end
        detto = table.concat(via, ", ")
    end
    if detto ~= tagliato then
        tagliato = detto
        if detto ~= "" and log then
            log("salvataggio: non ci sta tutto, lascio fuori " .. detto)
        end
    end
    return nuovo .. scrivi_chat(D, MAX - #nuovo - #";fine=1") .. ";fine=1"
end

function M.leggi(s: string): any?
    if string.sub(s, 1, 4) ~= "AU1;" or string.sub(s, -7) ~= ";fine=1" then
        return nil
    end
    local v: { [string]: any } = {}
    for k, x in string.gmatch(s, "([%a]+)=([^;]*)") do
        v[k] = x
    end
    local d: any = { ops = tonumber(v.ops), da_pagare = tonumber(v.paga), giorni = tonumber(v.giorni), tenute = {}, pagato = {}, fatti = {},
        inc = { stato = "riposo", ultimi = {} }, baule = leggi_pezzi(v.baule or ""), opv = tonumber(v.opv) or 0,
        ripresi = leggi_pezzi(v.ripr or ""), dubbi = leggi_pezzi(v.dub or ""), avanzo = leggi_pezzi(v.avz or ""),
        foto = if (v.fot or "") ~= "" then decifra(v.fot) else nil,
        chat = {}, chat_coda = {}, chat_nuovi = 0 }
    if not (d.ops and d.da_pagare and d.giorni and v.p and v.f and v.op) then
        return nil
    end
    if v.tenuta == "1" then -- partite di prima: non c'e' scritto chi
        d.tenute["?"] = true
    elseif v.tenuta and v.tenuta ~= "0" then
        for chi in string.gmatch(v.tenuta, "[^,]+") do
            d.tenute[decifra(chi)] = true
        end
    end
    d.pagato = leggi_pezzi(v.p)
    for nome, g, come in string.gmatch(v.f, "([^,:]+):(%d+):([^,:]*)") do
        d.fatti[decifra(nome)] = { g = tonumber(g), come = decifra(come) }
    end
    d.visti = {}
    for id in string.gmatch(v.obv or "", "[^,]+") do
        d.visti[decifra(id)] = true
    end
    local giorno, dovuti, altro = string.match(v.quo or "", "^(%d+):(%d+)(.*)$")
    local u, notti = string.match(altro or "", "^:(%d+):(%d+)$")
    d.quota = if giorno then { g = tonumber(giorno), dovuti = tonumber(dovuti), u = tonumber(u or ""), notti = tonumber(notti or "") } else nil
    d.rinuncia = if (v.rin or "") ~= "" then decifra(v.rin) else nil
    d.minimi = leggi_pezzi(v.mni or "")
    local covo, chi, pct, pagata, fatto = string.match(v.op, "^([^:]+):([^:]*):([^:]*):([^:]*):([01])$")
    if covo then
        d.op = { covo = decifra(covo), chi = if chi ~= "" then decifra(chi) else nil, pct = tonumber(pct),
            pagata = tonumber(pagata), consegnato = if fatto == "1" then true else nil }
    end
    if d.op and v.vop == "1" then
        d.op.vecchia = true
    end
    if d.op and v.ser == "1" then
        d.op.sera = true
    end
    local cc, cp, cd, cn = string.match(v.cred or "", "^([^:]*):(%d+):(%d+):([^:]*)$")
    d.cred = if cc then { covo = decifra(cn), fase = "rientro", consegnato = true, chi = if cc ~= "" then decifra(cc) else nil, pct = tonumber(cp), pagata = tonumber(cd) } else nil
    d.lasciati, d.posto = leggi_pezzi(v.las or ""), if (v.pos or "") ~= "" then decifra(v.pos) else nil
    local pg, pgr, patt = string.match(v.prm or "", "^(%d*):(%d*):(%d*)$")
    local detto, avvisato, frase = string.match(v.ctr or "", "^(1?):(1?):([1-4]?)$")
    d.prom = { g = tonumber(pg or ""), gr = tonumber(pgr or ""), att = tonumber(patt or ""), su = tonumber(v.psu or ""), vis = tonumber(v.prv or ""),
        fuori = tonumber(detto or ""), avv = tonumber(avvisato or ""), ult = tonumber(frase or ""), dal = tonumber(v.pda or ""),
        frasi = leggi_frasi(v.frs or "") }
    if v.gir then
        d.giro = {}
        for i in string.gmatch(v.gir, "%d+") do
            local c = M.covi[tonumber(i) :: number]
            if c then
                d.giro[c.nome] = true
            end
        end
    end
    d.vista = if (v.vst or "") ~= "" then decifra(v.vst) else nil
    d.vecchi = if (v.vec or "") ~= "" then leggi_pezzi(v.vec) else nil
    local pct_c, tetto, dato, chiusa, di = string.match(v.cons or "", "^(%d+):(%d+):(%d+):(1?):([^:]*)$")
    if pct_c then
        d.cons = { pct = tonumber(pct_c), tetto = tonumber(tetto), dato = tonumber(dato), chiusa = if chiusa == "1" then true else nil, chi = if di ~= "" then decifra(di) else nil }
    end
    local busta, da_dire = string.match(v.busta or "", "^(%d+):(%d*)$")
    d.busta, d.busta_da = tonumber(busta or ""), tonumber(da_dire or "")
    -- senza la chiave intro (0.5.0), o con una fase sconosciuta, d.intro resta nil: decide M.migra
    local fase, rif, msg, reg0, guidata, vet, resto = string.match(v.intro or "", "^(%a+):(%d*):(%d*):(%d*):(%d*):(%d*)([%d:]*)$")
    if fase and table.find(M.FASI, fase) then
        d.intro = { fase = fase, rif = tonumber(rif), msg = tonumber(msg), reg0 = tonumber(reg0), guidata = tonumber(guidata), vet = tonumber(vet) }
        local rip, ora = string.match(resto, "^:(%d+):(%d+)$")
        d.intro.rip, d.intro.ora = tonumber(rip or ""), tonumber(ora or "")
    elseif v.intro then
        log("salvataggio: fase dell'introduzione non riconosciuta: " .. tostring(v.intro))
    end
    local stato, del, testo, ultimi = string.match(v.inc or "", "^(%a+):([^:]*):([^:]*):([^:]*)$")
    if stato then
        d.inc = { stato = stato, covo = if del ~= "" then decifra(del) else nil, testo = if testo ~= "" then decifra(testo) else nil, ultimi = {} }
        for nome in string.gmatch(ultimi, "[^|]+") do
            table.insert(d.inc.ultimi, decifra(nome))
        end
    end
    leggi_chat(d, v.chat or "")
    return d
end

-- pronta: l'introduzione e' collegata, un giocatore nuovo parte da "attesa". Senza, parte come prima ("attivo")
function M.inizia(l: any, pronta: boolean?)
    log = l
    intro_pronta = pronta == true
end

local function copia(v: any): any
    if type(v) ~= "table" then
        return v
    end
    local t = {}
    for k, x in v do
        t[k] = copia(x)
    end
    return t
end

-- appena letti i dati dello script, prima di cambiarli
function M.prima_copia(D: any)
    if next(D) == nil or D.intro ~= nil or vise.storage.get(COPIA) ~= nil then
        return
    end
    local ok, fatto = pcall(vise.storage.set, COPIA, copia(D))
    log(if ok and fatto == true then "dati di prima copiati in " .. COPIA else "copia dei dati di prima non riuscita: " .. tostring(fatto))
end

-- mette le chiavi nuove dove mancano. Senza "intro": chi ha gia' giocato con la mod e' "attivo" e non vede l'introduzione
function M.migra(D: any)
    if type(D.intro) ~= "table" or not table.find(M.FASI, D.intro.fase) then
        local gia = D.ops > 0 or D.da_pagare > 0 or D.op ~= nil or next(D.fatti) ~= nil
        D.intro = if gia or not intro_pronta then { fase = "attivo", vet = 1 } else { fase = "attesa" }
    end
    if type(D.inc) ~= "table" then
        D.inc = { stato = "riposo" }
    end
    D.inc.ultimi = D.inc.ultimi or {}
    D.baule, D.opv = D.baule or {}, D.opv or 0
    D.ripresi, D.dubbi, D.visti, D.minimi = D.ripresi or {}, D.dubbi or {}, D.visti or {}, D.minimi or {}
    D.lasciati, D.prom = D.lasciati or {}, D.prom or {}
    if D.vecchi == nil and D.ops == 0 then -- mai consegnato: nel taxi non c'e' niente di suo
        D.vecchi = {}
    end
    if D.busta == nil and D.op then -- dati di prima della consegna nel baule
        D.op.vecchia = true
    end
    D.busta = math.min(D.busta or 0, D.da_pagare)
    D.chat, D.chat_coda, D.chat_nuovi = D.chat or {}, D.chat_coda or {}, D.chat_nuovi or 0
    if type(D.giro) ~= "table" then
        D.giro = {}
        semina(D)
    end
end

-- "Ricomincia da zero": prima una copia di tutto, poi si azzera quello che riguarda la partita. Senza copia non si tocca niente.
-- Restano punti della base, porta, covi scoperti, lingua, chi ha la tenuta addosso, e gli oggetti gia' pagati (non si pagano due volte)
function M.azzera(D: any): boolean
    local posto = 1
    while posto < 5 and vise.storage.get("assalto_copia_" .. posto) ~= nil do -- le prime sono le piu' preziose: si riscrive solo la quinta
        posto += 1
    end
    local ok, fatto = pcall(vise.storage.set, "assalto_copia_" .. posto, copia(D))
    if not ok or fatto ~= true then
        log("copia prima di ricominciare non riuscita: " .. tostring(fatto))
        return false
    end
    log("dati di prima copiati in assalto_copia_" .. posto)
    D.ops, D.da_pagare, D.giorni, D.fatti, D.op = 0, 0, 0, {}, nil
    D.intro, D.inc, D.baule, D.opv, D.chat, D.chat_coda, D.chat_nuovi = { fase = "attesa" }, nil, nil, nil, nil, nil, nil
    D.cons, D.busta, D.busta_da, D.ripresi, D.dubbi, D.foto, D.avanzo, D.visti, D.quota, D.rinuncia, D.minimi = nil, 0, nil, {}, {}, nil, {}, {}, nil, nil, {}
    D.cred, D.lasciati, D.posto, D.vecchi, D.prom, D.vista = nil, {}, nil, {}, nil, nil
    D.giro = {}
    M.migra(D)
    return true
end

local function metti(D: any)
    sporco = true
    if not partita or not scrivibile then
        return
    end
    local s = M.scrivi(D)
    local ok, fatto, perche = false, nil, "troppo lungo"
    if #s <= MAX then
        ok, fatto, perche = pcall((vise :: any).gameui.save_set, NOME, partita, s)
    end
    if ok and fatto then
        sporco, rifiuto = false, nil
        return
    end
    local r = tostring(if ok then perche else fatto or perche)
    if r ~= rifiuto then
        rifiuto = r
        log("salvataggio: stato non scritto: " .. r)
    end
end

-- lo stato e' cambiato: va nella partita, e finira' sul disco col prossimo salvataggio del gioco
function M.tieni(D: any)
    metti(D)
    if partita and scrivibile and not sporco and not vise.storage.get(PASSATI) then
        vise.storage.set(PASSATI, true)
    end
end

-- a ogni giro. Torna true se e' stata caricata un'altra partita: quello che stava succedendo non vale piu'
function M.passo(D: any): boolean
    local g = (vise :: any).gameui
    if type(g) ~= "table" or type(g.save_get) ~= "function" or type(g.save_set) ~= "function" then
        return false
    end
    local ok, gen, testo, perche = pcall(g.save_get, NOME)
    if not ok or type(gen) ~= "number" then
        local r = tostring(if ok then perche or testo else gen)
        if r ~= muto then
            muto = r
            log("salvataggio: la partita non risponde (" .. r .. "), per ora uso la copia dello script")
        end
        return false
    end
    if gen == partita then
        if sporco then
            metti(D)
        end
        return false
    end
    partita, sporco, rifiuto, muto = gen, false, nil, nil
    scrivibile = perche == nil
    if perche ~= nil then
        log("salvataggio " .. gen .. ": non leggibile (" .. tostring(perche) .. "), uso la copia dello script")
        return true
    end
    if testo == nil then
        if vise.storage.get(PASSATI) then
            -- una partita piu' vecchia o un altro posto: il grado resta, la paga e l'operazione dell'altra partita no
            local a_meta = D.intro.fase ~= "attivo" -- a meta' dell'introduzione nell'altra: qui e' da fare
            D.da_pagare, D.pagato, D.op, D.tenute = 0, {}, nil, {}
            D.intro, D.inc, D.baule, D.opv, D.chat, D.chat_coda, D.chat_nuovi = nil, nil, nil, nil, nil, nil, nil
            D.cons, D.busta, D.busta_da, D.ripresi, D.dubbi, D.foto, D.avanzo, D.visti, D.quota, D.rinuncia, D.minimi = nil, 0, nil, {}, {}, nil, {}, {}, nil, nil, {}
            D.cred, D.lasciati, D.posto, D.vecchi, D.prom, D.vista = nil, {}, nil, {}, nil, nil
            D.giro = {}
            if a_meta then
                D.intro = { fase = "attesa" }
            end
            M.migra(D)
            log("salvataggio " .. gen .. ": senza dati della mod, niente paga in attesa")
        else
            log("salvataggio " .. gen .. ": ancora senza dati della mod, ci metto quelli attuali")
        end
        metti(D)
        return true
    end
    local d = M.leggi(tostring(testo))
    if not d then
        scrivibile = false -- dati di un'altra versione: non si toccano
        log("salvataggio " .. gen .. ": dati non riconosciuti, uso la copia dello script")
        return true
    end
    D.ops, D.da_pagare, D.giorni, D.pagato, D.fatti, D.op, D.tenute = d.ops, d.da_pagare, d.giorni, d.pagato, d.fatti, d.op, d.tenute
    D.intro, D.inc, D.baule, D.opv, D.chat, D.chat_coda, D.chat_nuovi = d.intro, d.inc, d.baule, d.opv, d.chat, d.chat_coda, d.chat_nuovi
    D.cons, D.busta, D.busta_da, D.ripresi, D.dubbi, D.foto, D.avanzo, D.visti, D.quota, D.rinuncia, D.minimi = d.cons, d.busta, d.busta_da, d.ripresi, d.dubbi, d.foto, d.avanzo, d.visti, d.quota, d.rinuncia, d.minimi
    D.cred, D.lasciati, D.posto, D.vecchi, D.prom, D.vista = d.cred, d.lasciati, d.posto, d.vecchi, d.prom, d.vista
    local prima = if type(D.giro) == "table" then D.giro else {}
    D.giro = d.giro
    M.migra(D)
    if not d.giro then -- partita senza la chiave: vale anche quello che ricorda lo script. Da adesso sta nella partita
        local mio = del_gioco()
        for nome, si in prima do
            if si and mio[nome] then
                D.giro[nome] = true
            end
        end
        chiudi_giro(D)
        metti(D)
    end
    log(string.format("salvataggio %d: %d operazioni, $%d da ricevere%s", gen, D.ops, D.da_pagare,
        if D.op then ", operazione aperta" else ""))
    return true
end

return M
