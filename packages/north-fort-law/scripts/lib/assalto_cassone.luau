--!strict
-- Finding, placing and removing an object of ours (the chest and the safe, assalto_arredo.luau), and knowing when a search is safe.
-- VISE::_CREATE_OBJECT gives no handle back, so an object is looked up by model at its place, before and after asking.
local M: any = {}
local Nativi = require("@/assalto_nativi") -- una funzione che fallisce dentro il gioco non si chiama piu'

local VUOTO = string.rep("\0", 16)

export type Posto = { x: number, y: number, z: number, yaw: number } -- yaw in gradi

local function n(name: string, sig: string, ...): (boolean, any, any, any)
    if M.annuncia then
        M.annuncia("cassone", name)
    end
    return Nativi.prova(name, sig, ...)
end

local function esiste(h: any): boolean
    if type(h) ~= "string" or vise.native.handle_valid(h) ~= true then
        return false
    end
    local ok, e = n("ENTITY::DOES_ENTITY_EXIST", "h->b", h)
    return ok and e == true
end

-- Le GET_CLOSEST_* possono fallire mentre il mondo si carica (Kerosene, game.cpp): si cerca solo dopo dieci secondi tranquilli, vicino a Jason
-- vivo, non in corsa con l'auto, col terreno caricato, e una volta al secondo per modello
local TROVA = "OBJECT::GET_CLOSEST_OBJECT_OF_TYPE"
local CALMA, OGNI, CORSA = 10, 1, 8 -- secondi, secondi, metri al secondo
local chi: string? = nil
local ux, uy, adesso, da, morto = 0, 0, -math.huge, 0, true
local ultime: { [string]: number } = {}

-- a ogni giro: caricamento (giri che mancano), altro personaggio, morte e salto di posto fanno ripartire l'attesa
function M.segui(p: string, x: number, y: number, t: number, e_morto: boolean)
    local dt = t - adesso
    if p ~= chi or e_morto or dt > 1 or math.sqrt((x - ux) ^ 2 + (y - uy) ^ 2) > 20 + 150 * dt then
        da = t
    end
    chi, ux, uy, adesso, morto = p, x, y, t, e_morto
end
function M.calma(): boolean
    return chi ~= nil and not morto and adesso - da >= CALMA
end
-- si puo' cercare adesso?
function M.pronto(): boolean
    if Nativi.guasta(TROVA) or not M.calma() then
        return false
    end
    local oks, v = n("ENTITY::GET_ENTITY_SPEED", "h->f32", chi)
    local okc, c = n("ENTITY::HAS_COLLISION_LOADED_AROUND_ENTITY", "h->b", chi)
    return oks and type(v) == "number" and v < CORSA and okc and c == true
end
-- il riferimento, e se si e' cercato davvero: se no non si sa, e non se ne crea un altro. subito = all'uscita, senza aspettare il secondo
local function cerca(q: any, che: string, raggio: number, subito: boolean?): (string?, boolean)
    if not subito and adesso - (ultime[che] or -math.huge) < OGNI or not M.pronto() then
        return nil, false
    end
    ultime[che] = adesso
    for _, missione in { true, false } do
        if M.annuncia then
            M.annuncia("cassone", TROVA)
        end
        local ok, h = Nativi.severa(TROVA, "v3,f32,u64,u64,b->h", q.x, q.y, q.z, raggio, che, 0, missione)
        if not ok then
            return nil, false
        end
        if ok and esiste(h) then
            local okm, m = n("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
            if okm and type(m) == "string" and string.upper(m) == string.upper(che) then
                return h, true
            end
        end
    end
    return nil, true
end

local function sistema(h: string, q: Posto)
    n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
    n("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", h, q.x, q.y, q.z, false, false, false, 0.0)
    n("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", h, 0.0, 0.0, math.rad(q.yaw), 2, true) -- radianti
    n("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, true, true, false)
    n("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", h, true)
    local ok, _, _, rz = n("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", h, 2)
    pcall(vise.log, string.format("assalto: cassone pronto, yaw %s (chiesto %.3f)", tostring(ok and rz), math.rad(q.yaw)))
end

local function togli(h: string)
    if not esiste(h) then
        return
    end
    n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
    local b = buffer.fromstring(h)
    n("OBJECT::DELETE_OBJECT", "buf->", b)
    if buffer.tostring(b) ~= VUOTO then
        n("ENTITY::_DELETE_ENTITY_DEFERRED", "h->", h)
    end
end

M.cerca, M.togli, M.sistema = cerca, togli, sistema -- anche per assalto_arredo.luau

return M
