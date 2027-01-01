-- Azeroth-Seuche: Ansteckung, Impfpass und Speichern
local ADDON, ns = ...
local L, Diseases = ns.L, ns.Diseases

ns.VERSION = "0.9.3"
local MAX_ACTIVE = 3
local IMMUNE = 600             -- so lange schützt eine überstandene Krankheit
local FIGHT_CHANCE, TOUCH_CHANCE, MUTATION_CHANCE = 0.04, 0.10, 0.05
local CREATURE_PAUSE = 1800    -- nach einer Ansteckung durch Kreaturen, Spieler betrifft das nicht
local TOUCH_PAUSE = 60
local TIPSY_CHANCE = 0.25
local WEIGHT = { 60, 40, 30, 0 }
-- Je seltener die Krankheit, desto öfter wehrt man sie ab
local RARITY_CHANCE = { 1, 0.7, 0.4, 0.2 }
local TYPE_BY_NAME = { Beast = 1, Wildtier = 1, Dragonkin = 2, Drachkin = 2, Demon = 3, ["Dämon"] = 3, Elemental = 4, Elementar = 4,
    Giant = 5, Riese = 5, Undead = 6, Untoter = 6, Humanoid = 7, Critter = 8, Kleintier = 8, Mechanical = 9, Mechanisch = 9 }

ns.TYPE_BY_NAME = TYPE_BY_NAME

-- db: Impfpass und Einstellungen, für alle Charaktere gemeinsam
-- me: wie es diesem einen Charakter gerade geht
local db, me
ns.random = math.random

------------------------------------------------------------------ Helfer
-- Forever gibt manche Werte nur als "geheim" heraus. Die darf man nicht anfassen.
function ns.Safe(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
local Safe = ns.Safe

function ns.Read(fn, ...)
    if not fn then return end
    local ok, a, b = pcall(fn, ...)
    if ok then return Safe(a), Safe(b) end
end
local Read = ns.Read

function ns.Chat(msg) print("|cff7fd43f" .. L.TITLE .. ":|r " .. msg) end

function ns.RarityText(d)
    return d.isStreamer and L.STREAMER_RARITY[d.rarity] or L.RARITY[d.rarity]
end

function ns.Colored(d)
    local c = ns.RARITY_COLORS[d.rarity]
    return ("|cff%02x%02x%02x%s|r"):format(c[1] * 255, c[2] * 255, c[3] * 255, d.name)
end

-- Voller Name: bei anderen Spielern liefert Forever Vor- und Nachname getrennt
function ns.UnitFull(unit)
    local first, last = Read(UnitName, unit)
    if type(first) ~= "string" or first == "" then return end
    if type(last) == "string" and last ~= "" then
        local c = Constants and Constants.CharacterNameSeparatorConsts
        return first .. (c and c.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. last
    end
    return first
end

-- Ohne Namen gilt ein Emote dem aktuellen Ziel
function ns.Emote(token)
    if DoEmote then pcall(DoEmote, token)
    elseif C_ChatInfo.PerformEmote then pcall(C_ChatInfo.PerformEmote, token) end
end

------------------------------------------------------------------ Zustand
local function find(id)
    for i, a in ipairs(me.active) do if a.id == id then return i, a end end
end

function ns.DB() return db end
function ns.Me() return me end
function ns.Active() return me.active end
function ns.Options() return db.options end
function ns.Record(id) return db.records[id] end
function ns.Given() return db.given end

function ns.Known()
    local n = 0
    for id in ipairs(Diseases) do if db.records[id] then n = n + 1 end end
    return n, #Diseases
end

-- Die Krankheit, die beim Niesen weitergegeben wird
function ns.Selected()
    local _, a = find(me.selected)
    return a or me.active[#me.active]
end

function ns.CycleSelected()
    if #me.active == 0 then return end
    local i = find(ns.Selected().id)
    me.selected = me.active[i % #me.active + 1].id
    ns.Changed()
end

function ns.Changed() if ns.UI then ns.UI.Refresh() end end

-- "ok", "has" oder "immune"
function ns.CanCatch(id)
    if find(id) then return "has" end
    if (me.immune[id] or 0) > time() then return "immune" end
    return "ok"
end

------------------------------------------------------------------ Ausbreitung
-- Stufe nach Länge der Ansteckungskette: Einzelfall, Ausbruch, Epidemie, Pandemie.
-- Wie viele insgesamt krank sind, kann kein Addon wissen.
local SPREAD = { 1, 10, 50, 250 }
ns.PANDEMIC = #SPREAD
local ALARM_PAUSE = 86400      -- höchstens ein Pandemie-Alarm am Tag je Krankheit

function ns.Spread(link)
    local stage = 1
    for i, from in ipairs(SPREAD) do if link >= from then stage = i end end
    return stage
end

-- Darf der große Alarm kommen? Merkt sich die Zeit, damit er etwas Besonderes bleibt.
function ns.Alarm(id)
    local r = db.records[id]
    if not r or (r.alarm or 0) > time() then return false end
    r.alarm = time() + ALARM_PAUSE
    return true
end

------------------------------------------------------------------ Anstecken
-- Springt die Krankheit über? Streamer-Seuchen immer, die sollen sich ausbreiten.
function ns.Jumps(id)
    local d = Diseases[id]
    return d.isStreamer or ns.random() < (RARITY_CHANCE[d.rarity] or 1)
end

-- kind: "player", "npc", "pet", "starter" oder "mutation"; link = wievieltes Glied der Kette
function ns.Catch(id, kind, who, link)
    local d = Diseases[id]
    if not d or ns.CanCatch(id) ~= "ok" then return false end
    local now = time()
    if #me.active >= MAX_ACTIVE then
        -- Die älteste muss weichen, aber nicht die, die der Arzt gerade behandelt
        local out = me.order and me.active[1].id == me.order.id and 2 or 1
        me.immune[me.active[out].id] = now + IMMUNE
        ns.Map.Cured(table.remove(me.active, out))
    end
    link = link or 1
    me.active[#me.active + 1] = { id = id, till = now + d.minutes * 60, link = link, from = now, pet = kind == "pet" or nil }
    me.selected = id
    ns.Map.Caught(me.active[#me.active])

    local r, isNew = db.records[id], false
    if r then
        r.n = r.n + 1
        r.far = math.max(r.far or r.link, link)
        r.link = math.min(r.link, link)
    else
        isNew = true
        r = { n = 1, given = 0, first = now, kind = kind, who = who, link = link, far = link, zone = Read(GetZoneText) }
        db.records[id] = r
    end
    local from = ns.Origin(kind, who)
    if d.patient and kind == "player" and link == 2 then from = L.DIRECT:format(d.streamer) end
    ns.Chat(L.CHAT_CAUGHT:format(ns.Colored(d), from))
    ns.UI.Card(d, kind == "mutation" and L.CARD_MUTATION or kind == "pet" and L.CARD_PET or isNew and L.CARD_NEW or L.CARD_AGAIN, from, id, link)
    ns.Effects.Fresh(d)
    ns.Effects.Update()
    ns.Doctor.Expect()
    ns.Lab.Caught(kind, d.name)
    ns.Changed()

    if #me.active >= 2 and id ~= ns.MUTATION and ns.random() < MUTATION_CHANCE then
        ns.Catch(ns.MUTATION, "mutation")
    end
    return true
end

-- Beendet eine Krankheit sofort, zum Beispiel durch einen Heilzauber
function ns.EndDisease(id)
    local i = find(id)
    if not i then return false end
    ns.Map.Cured(table.remove(me.active, i))
    me.immune[id] = time() + IMMUNE
    ns.Effects.Update()
    ns.Changed()
    return true
end

function ns.Origin(kind, who)
    if kind == "starter" then return L.CAUGHT_STARTER end
    if kind == "mutation" then return L.CAUGHT_MUTATION end
    if kind == "patient" then return L.PATIENT_ZERO end
    if kind == "pet" then return L.CAUGHT_PET:format(who or L.PET) end
    return L.CAUGHT_FROM:format(who or L.NPC)
end

function ns.CountGiven(id)
    db.given = db.given + 1
    local r = db.records[id]
    if r then r.given = r.given + 1 end
    ns.Changed()
end

function ns.Tick()
    local now, changed = time(), false
    for i = #me.active, 1, -1 do
        local a = me.active[i]
        -- Eine laufende Anordnung hält die Krankheit fest, sonst verpufft die Belohnung
        if a.till <= now and not (me.order and me.order.id == a.id) then
            ns.Map.Cured(table.remove(me.active, i))
            -- Zählt ab dem Krankheitsende, auch wenn man da nicht im Spiel war
            me.immune[a.id] = a.till + IMMUNE
            ns.Chat(L.CHAT_CURED:format(ns.Colored(Diseases[a.id])) .. (a.id == ns.MUTATION and " " .. L.CURED_2005 or ""))
            changed = true
        end
    end
    if changed then ns.Effects.Update() ns.Changed() end
    ns.UI.UpdateButton()
end

------------------------------------------------------------------ Hakkars Andenken: Es war 2005
-- Am 13. September 2005 entkam Hakkars "Verdorbenes Blut" aus Zul'Gurub. Schuld waren die Begleiter: Wer sie
-- krank wegschickte, holte sie in der Hauptstadt krank wieder heraus. Genau das passiert hier auch, nur harmlos.
local CITY_PAUSE = 600
local petOut, petName, city, cityAt = nil, nil, nil, -CITY_PAUSE

local function watchPet()
    local out = Read(UnitExists, "pet")
    if type(out) ~= "boolean" then return end
    if out then petName = Read(UnitName, "pet") end
    local _, a = find(ns.MUTATION)
    -- Vom Begleiter zurückbekommen zählt nicht noch einmal, sonst hört es nie auf
    if petOut and not out and a and not a.pet and not me.petGerm then
        me.petGerm = type(petName) == "string" and petName or true
        ns.Chat(L.PET_TAKES:format(petName or L.PET))
    end
    petOut = out
    if out and me.petGerm and not a and db.options.infectable and not InCombatLockdown() and ns.CanCatch(ns.MUTATION) == "ok" then
        local name = me.petGerm
        me.petGerm = nil
        if ns.Catch(ns.MUTATION, "pet", type(name) == "string" and name or nil) then ns.Effects.Shout(Diseases[ns.MUTATION], L.PET_SHOUT) end
    end
end

-- Wer Hakkars Andenken in eine Hauptstadt trägt, bekommt einen passenden Spruch
local function watchCity()
    local map = Read(C_Map.GetBestMapForUnit, "player")
    if not map or map == city then return end
    city = map
    local a = ns.Selected()
    if not ns.CityRaces[map] or not a or a.id ~= ns.MUTATION or GetTime() - cityAt < CITY_PAUSE or InCombatLockdown() then return end
    cityAt = GetTime()
    ns.Effects.Shout(Diseases[a.id], L.CITY_2005[map] or L.CITY_2005[0])
end

------------------------------------------------------------------ Ansteckung durch Kreaturen
-- Merkt sich nur Typ und Name, keine Kampfwerte
local function creature(unit)
    if Read(UnitExists, unit) ~= true or Read(UnitIsPlayer, unit) ~= false then return end
    if Read(UnitPlayerControlled, unit) then return end
    local name = Read(UnitName, unit)
    local typeName, typeID = Read(UnitCreatureType, unit)
    return { name = name, label = typeName, guid = Read(UnitGUID, unit), kind = typeID or TYPE_BY_NAME[typeName or ""] or 0,
        murloc = type(name) == "string" and name:lower():find("murloc", 1, true) ~= nil }
end

-- Seuche des Gebiets, in dem man gerade steht
function ns.ZoneDisease()
    local map = Read(C_Map.GetBestMapForUnit, "player")
    for _ = 1, 6 do
        if not map or map == 0 then return end
        if ns.ZoneByMap[map] then return ns.ZoneByMap[map], map end
        local info = Read(C_Map.GetMapInfo, map)
        map = info and info.parentMapID
    end
end

-- Zieht eine passende Krankheit; schon aktive und immune zählen nicht mit
function ns.Pick(c)
    local pool, sum = {}, 0
    for id, d in ipairs(Diseases) do
        local fits = d.types[c.kind]
        if c.murloc then fits = d.key == "MURLOC" end
        if fits and ns.CanCatch(id) == "ok" then
            sum = sum + WEIGHT[d.rarity]
            pool[#pool + 1] = { id, sum }
        end
    end
    -- Die Gebietsseuche hat Vorrang, solange sie noch in der Akte fehlt
    local zone = ns.ZoneDisease()
    if zone and ns.CanCatch(zone) == "ok" then
        sum = sum + (db.records[zone] and 15 or 90)
        pool[#pool + 1] = { zone, sum }
    end
    local city = c.touch and ns.CityRaces[Read(C_Map.GetBestMapForUnit, "player") or 0]
    for _, id in ipairs(city or {}) do
        if ns.CanCatch(id) == "ok" then
            sum = sum + (db.records[id] and 15 or 90)
            pool[#pool + 1] = { id, sum }
        end
    end
    local roll = ns.random() * sum
    for _, p in ipairs(pool) do if roll <= p[2] then return p[1] end end
end

-- Würfelt, ob eine Kreatur ansteckt
local function creatureCatch(c, chance)
    local now = time()
    if not db.options.infectable or (me.creatureFree or 0) > now or ns.random() >= chance then return false end
    local id = ns.Pick(c)
    if not id or not ns.Jumps(id) then return false end
    me.creatureFree = now + CREATURE_PAUSE
    return ns.Catch(id, "npc", c.name)
end

local foe
local function watchFoe()
    if InCombatLockdown() and Read(UnitAffectingCombat, "target") then foe = creature("target") or foe end
end

local function fightOver()
    local c = foe
    foe = nil
    if c then creatureCatch(c, FIGHT_CHANCE) end
end

local touchAt = -TOUCH_PAUSE
function ns.Touch(unit)
    local c = creature(unit)
    if not c then return end
    ns.Lab.Creature(c)
    -- 2005 trugen Wachen und Händler die Seuche weiter, ohne selbst krank zu werden
    local a = ns.Selected()
    if a and a.id == ns.MUTATION then return ns.Chat(L.NPC_CARRIER:format(c.name or L.NPC)) end
    local rest = (me.creatureFree or 0) - time()
    if db.options.infectable and rest > 0 then return ns.Chat(L.NPC_REST:format(math.ceil(rest / 60))) end
    if GetTime() - touchAt < TOUCH_PAUSE then return end
    touchAt = GetTime()
    c.touch = true
    if not creatureCatch(c, TOUCH_CHANCE) then ns.Chat(L.NPC_CLEAN:format(c.name or L.NPC)) end
end

-- Volk eines Spielers; der interne Name der Himmelsgeborenen ist nicht gesichert
local function raceDisease(unit)
    local name, file = Read(UnitRace, unit)
    if ns.RaceDisease[file or ""] then return ns.RaceDisease[file] end
    local all = (tostring(name) .. tostring(file)):lower()
    if all:find("sky", 1, true) or all:find("shendorei", 1, true) or all:find("himmelsgebor", 1, true) then return ns.RaceDisease.Skyborne end
end

-- Wer Spieler anniest, kann sich deren Volksseuche holen, auch wenn sie das Addon nicht haben
function ns.TouchPlayer(unit, name)
    if not db.options.infectable or (me.creatureFree or 0) > time() or GetTime() - touchAt < TOUCH_PAUSE then return false end
    touchAt = GetTime()
    local id = raceDisease(unit)
    if not id or ns.random() >= TOUCH_CHANCE or ns.CanCatch(id) ~= "ok" or not ns.Jumps(id) then return false end
    me.creatureFree = time() + CREATURE_PAUSE
    return ns.Catch(id, "npc", name)
end

-- Wer wirklich trinkt, bekommt vielleicht den Zwergen-Schwips
local function onSystem(msg)
    msg = Safe(msg)
    if type(msg) ~= "string" or not db.options.infectable then return end
    for i = 2, 4 do
        if msg == _G["DRUNK_MESSAGE_SELF" .. i] then
            if ns.random() < TIPSY_CHANCE then ns.Catch(ns.TIPSY, "npc", L.TAVERN) end
            return
        end
    end
end

------------------------------------------------------------------ Befehle
function AzerothSeuche_Toggle() ns.UI.Toggle() end

SLASH_AZEROTHSEUCHE1, SLASH_AZEROTHSEUCHE2 = "/seuche", "/plague"
SlashCmdList.AZEROTHSEUCHE = function(msg)
    msg = (msg or ""):lower():match("^%s*(%S*)")
    if msg == "status" then
        local s = ns.Net.stats
        ns.Chat(L.STATUS:format(ns.VERSION, s.sent, s.replies, s.got, tostring(s.code), s.secret))
        ns.Chat(L.STATUS_SEARCH:format(s.asked, s.found, tostring(s.askCode), s.hover, s.blind, s.side, s.again))
        ns.Chat(ns.Map.Status())
        local h = ns.Doctor.heals
        ns.Chat(L.STATUS_HEAL:format(h.seen, h.own, h.cured))
        local zone, map = ns.ZoneDisease()
        local works = ns.Senses.works
        ns.Chat(L.STATUS_ZONE:format(tostring(Read(C_Map.GetBestMapForUnit, "player")), map and ns.ZoneName(map) or "?", tostring(zone),
            works == nil and "?" or works and L.ON or L.OFF, tostring(select(2, Read(UnitRace, "player")))))
    elseif msg == "ausbruch" or msg == "outbreak" then ns.Streamer.Outbreak()
    elseif msg == "pandemie" or msg == "pandemic" then ns.UI.PandemicDemo()
    elseif msg == "legende" or msg == "legend" then ns.Streamer.Demo()
    elseif msg == "arzt" or msg == "doctor" then ns.Doctor.Visit()
    elseif msg == "schein" or msg == "note" then ns.UI.OpenNews()
    elseif msg == "forschung" or msg == "research" then ns.UI.ToggleLab()
    elseif msg == "suche" or msg == "search" then ns.Net.Search()
    elseif msg == "karte" or msg == "map" then ns.Map.ToggleShow()
    elseif msg == "minimap" then
        db.options.minimap = not db.options.minimap
        ns.UI.UpdateMinimap()
    elseif msg == "knopf" or msg == "button" then
        db.options.button = not db.options.button
        ns.UI.UpdateButton()
        ns.Chat(db.options.button and L.SHOWN or L.HIDDEN)
    elseif msg == "hilfe" or msg == "help" then ns.Chat(L.HELP)
    else ns.UI.Toggle() end
end
SLASH_AZEROTHSEUCHESNEEZE1, SLASH_AZEROTHSEUCHESNEEZE2 = "/anniesen", "/achoo"
SlashCmdList.AZEROTHSEUCHESNEEZE = function() ns.Net.Sneeze() end

------------------------------------------------------------------ Start
local function prepare()
    AzerothSeucheDB = AzerothSeucheDB or {}
    db = AzerothSeucheDB
    db.records = db.records or {}
    AzerothSeucheCharDB = AzerothSeucheCharDB or {}
    me = AzerothSeucheCharDB
    -- Bis 0.7.5 waren alle Charaktere gemeinsam krank. Den alten Zustand übernimmt der erste, der sich einloggt.
    for _, k in ipairs({ "active", "immune", "order", "lastOrder", "selected", "creatureFree", "rides" }) do
        if me[k] == nil then me[k] = db[k] end
        db[k] = nil
    end
    me.active, me.immune = me.active or {}, me.immune or {}
    db.given = db.given or 0
    db.options = db.options or {}
    for k, v in pairs({ effects = 2, sound = true, infectable = true, button = true, attacks = 1, camera = false, news = true, minimap = true, mapShow = true, mapShare = true, minimapAngle = 200 }) do
        if db.options[k] == nil then db.options[k] = v end
    end
    -- Gespeichertes, das diese Version nicht kennt, würde später Fehler auslösen
    for i = #me.active, 1, -1 do
        if not Diseases[me.active[i].id] then table.remove(me.active, i) end
    end
    local o = me.order
    if o and not (ns.Doctor.Orders[o.kind] and Diseases[o.id]) then me.order = nil end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        prepare()
    elseif event == "PLAYER_LOGIN" then
        ns.UI.Create()
        ns.Net.Start()
        ns.Map.Start()
        ns.Doctor.Start()
        ns.Lab.Start()
        -- Wer das Addon gerade erst hat, braucht keine Neuigkeiten
        if not db.started then db.newsSeen = ns.VERSION end
        C_Timer.After(4, ns.UI.ShowNews)
        ns.Senses.Start()
        self:RegisterEvent("CHAT_MSG_SYSTEM")
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        self:RegisterEvent("PLAYER_TARGET_CHANGED")
        self:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
        C_Timer.NewTicker(1, function() watchFoe() ns.Tick() ns.Map.Tick() watchPet() watchCity() end)
        ns.Chat(L.READY)
        C_Timer.After(5, function()
            ns.Effects.Update()
            if not db.started then
                db.started = true
                ns.Catch(ns.STARTERS[ns.random(#ns.STARTERS)], "starter")
                ns.Chat(L.STARTER)
            end
        end)
    elseif event == "CHAT_MSG_SYSTEM" then
        onSystem(name)
    else
        if event == "PLAYER_REGEN_ENABLED" then fightOver() ns.Map.Refresh() else watchFoe() end
        if event == "UPDATE_MOUSEOVER_UNIT" then return ns.Net.Hover() end
        if event == "PLAYER_TARGET_CHANGED" then ns.Streamer.Look() ns.Net.Look() end
        if event ~= "PLAYER_TARGET_CHANGED" then ns.Effects.Update() end
    end
end)
