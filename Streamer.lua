-- Azeroth-Seuche: Streamer-Seuchen
-- Jede geht nur von einem Charakter aus ("patient"). Nur er darf Kettenglied 1 sein, das prüft
-- der Empfänger am Absendernamen vom Server. Danach verbreiten alle sie weiter.
-- Neue Streamer nur mit deren Einverständnis, Nummern ab 101 fortlaufend, nie umsortieren.
local _, ns = ...
local L, Diseases, Read = ns.L, ns.Diseases, ns.Read
local DE = GetLocale() == "deDE"

local Streamer = { ids = {} }
ns.Streamer = Streamer

-- Stufe nach Followern auf Twitch. Ohne geprüfte Zahl bleibt es bei der Farbe für Streamer (5).
function ns.StreamerTier(followers)
    if not followers then return 5 end
    return followers >= 50000 and 4 or followers >= 10000 and 3 or followers >= 1000 and 2 or 1
end

-- Legendäre Seuchen: eigener Bildschirmeffekt mit dem Bild des Streamers, doppelte Dauer,
-- großer Auftritt (UI.Legend) und ein Titel für alle, die er selbst angesteckt hat.
-- move: "swirl" kreist, "down" regnet, "side" fliegt quer, "up" steigt auf
local LEGEND_MINUTES = 60
local function makeLegend(d, move)
    local c = d.color
    d.legend, d.minutes = true, LEGEND_MINUTES
    d.fx = { flow = move or "swirl", veil = { c[1], c[2], c[3], 0.1 }, wave = 0.04, icon = true }
end

-- Titel, wenn der Streamer einen selbst angesteckt hat. Glied 2 geht nur direkt von Patient Null aus.
function Streamer.Honor(id)
    local d, r = Diseases[id], ns.Record(id)
    if d and d.legend and r and r.link == 2 then return d.honor or L.HONOR_DIRECT:format(d.streamer) end
end

-- Der zuletzt verdiente Titel
function Streamer.BestHonor()
    local best, at
    for _, id in ipairs(Streamer.ids) do
        local title = Streamer.Honor(id)
        local first = title and ns.Record(id).first
        if title and (not at or first > at) then best, at = title, first end
    end
    return best
end

-- Zeigt allen, wie ein legendärer Auftritt aussieht, ohne etwas zu speichern
function Streamer.Demo()
    if InCombatLockdown() then return ns.Chat(L.PREVIEW_COMBAT) end
    local d = {}
    for k, v in pairs(Diseases[101]) do d[k] = v end
    d.rarity = 4
    makeLegend(d)
    ns.Chat(L.LEGEND_DEMO)
    ns.UI.Legend(d, L.DIRECT:format(d.streamer))
    ns.Effects.Preview(d, 16)
end

local function Add(id, d)
    local t = DE and d.de or d.en
    Streamer.ids[#Streamer.ids + 1] = id
    Diseases[id] = { key = d.key, rarity = ns.StreamerTier(d.followers), isStreamer = true, minutes = d.minutes, icon = "Interface\\Icons\\" .. d.icon, color = d.color,
        sound = d.sound, emote = d.emote, types = {}, patient = d.patient, region = d.region, streamer = d.streamer,
        name = t.name, text = t.text, symptoms = t.symptoms, cries = t.cries, prey = t.prey, pet = t.pet,
        honor = t.honor, hint = L.STREAMER_HINT:format(d.streamer) }
    if Diseases[id].rarity == 4 then makeLegend(Diseases[id], d.move) end
end

Add(101, {
    key = "MEAT", streamer = "PapaDerNerd", patient = "Papa Dernerd", region = "EU",
    minutes = 30, icon = "Ability_Hunter_Pet_Wolf", color = { 0.85, 0.2, 0.15 }, sound = "growl", emote = "GROWL",
    de = {
        name = "Wilder Fleischhunger",
        text = "Erst ging es dir nur um das Leder. Jetzt geht es um die Koteletts.",
        symptoms = { "Knurrender Magen", "Sabbern beim Anblick von Ebern", "Klaut dem Begleiter das Futter" },
        cries = { "FLEISCH!", "*knurr*", "Ist das noch gut?", "Wer hat hier Kotelett gesagt?", "Nur ein kleiner Bissen ..." },
        prey = { "Mmmh ... %s!", "%s, medium bitte.", "%s sieht zart aus.", "Dazu passt Senf: %s" },
        pet = "NICHT den Begleiter essen!",
    },
    en = {
        name = "Wild Meat Frenzy",
        text = "At first you only wanted the leather. Now it is all about the chops.",
        symptoms = { "Growling stomach", "Drooling at the sight of boars", "Steals the pet's food" },
        cries = { "MEAT!", "*growl*", "Is this still good?", "Did someone say chops?", "Just one little bite ..." },
        prey = { "Mmmh ... %s!", "%s, medium please.", "%s looks tender.", "Goes well with mustard: %s" },
        pet = "Do NOT eat the pet!",
    },
})

-- Forever hat keine Realms, der volle Name ist je Region einmalig. Wer mir schreibt, ist in
-- meiner Region, darum genügt es, die eigene zu prüfen.
local REGIONS = { "US", "KR", "EU", "TW", "CN" }
local function regionFits(d)
    local mine = REGIONS[Read(GetCurrentRegion) or 0]
    return mine == nil or mine == d.region
end

-- Schreibweise egal: Leerzeichen, Bindestrich und Großschreibung zählen nicht
local function key(name) return (name:lower():gsub("[%s%-]", "")) end

function Streamer.IsPatient(id, name)
    local d = Diseases[id]
    return d ~= nil and d.patient ~= nil and regionFits(d) and type(name) == "string" and key(name) == key(d.patient)
end

function Streamer.IsMine(id) return Streamer.IsPatient(id, ns.UnitFull("player")) end

-- Darf dieser Absender diese Krankheit mit diesem Kettenglied weitergeben?
function Streamer.Allowed(id, link, name)
    return not Diseases[id].patient or link > 1 or Streamer.IsPatient(id, name)
end

function Streamer.Known()
    local n = 0
    for _, id in ipairs(Streamer.ids) do if ns.Record(id) then n = n + 1 end end
    return n, #Streamer.ids
end

-- Nur Patient Null: Seuche ausbrechen lassen oder auffrischen
function Streamer.Outbreak(id)
    if not id then
        for _, i in ipairs(Streamer.ids) do if Streamer.IsMine(i) then id = i end end
    end
    if not id or not Streamer.IsMine(id) then return ns.Chat(L.NOT_PATIENT) end
    local me = ns.Me()
    for _, a in ipairs(me.active) do
        if a.id == id then
            a.till, a.link, me.selected = time() + Diseases[id].minutes * 60, 1, id
            a.from = time()
            ns.Effects.Fresh(Diseases[id])
            ns.Effects.Update()
            ns.Changed()
            return ns.Chat(L.OUTBREAK_AGAIN:format(ns.Colored(Diseases[id])))
        end
    end
    me.immune[id] = nil
    ns.Catch(id, "patient", nil, 1)
end

-- Fleischhunger: Tiere im Ziel werden kommentiert
local nextLook = 0
function Streamer.Look()
    if InCombatLockdown() or GetTime() < nextLook or ns.Options().effects == 0 then return end
    local a = ns.Selected()
    local d = a and Diseases[a.id]
    if not d or not d.prey or Read(UnitExists, "target") ~= true or Read(UnitIsPlayer, "target") ~= false then return end
    local text
    if Read(UnitIsUnit, "target", "pet") == true then
        text = d.pet
    else
        local typeName, typeID = Read(UnitCreatureType, "target")
        local name = Read(UnitName, "target")
        local kind = typeID or ns.TYPE_BY_NAME[typeName or ""]
        if (kind == 1 or kind == 8) and type(name) == "string" then text = d.prey[ns.random(#d.prey)]:format(name) end
    end
    if not text then return end
    nextLook = GetTime() + 12
    ns.Effects.Shout(d, text)
end
