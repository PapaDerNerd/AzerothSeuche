-- Azeroth-Seuche: Anniesen und Antworten
-- Alles läuft als unsichtbare Addon-Nachricht per Flüstern an genau einen Spieler.
--   S^Version^Krankheit^Kettenglied^Kennung   ich niese dich an
--   A^Ergebnis^Kennung                        1 angesteckt, 2 hat es schon, 3 immun, 4 will nicht, 5 abgewehrt
--   Q^Kennung                                 hast du das Addon auch? (Flüstern, Gruppe, Gilde oder Umkreis)
--   I^Kennung                                 ja, und ich bin ansteckbar (immer per Flüstern zurück)
-- Es wird nie Text von anderen übernommen, nur Zahlen. Der Name kommt vom Server.
local _, ns = ...
local L, Diseases, Safe, Read = ns.L, ns.Diseases, ns.Safe, ns.Read
local PREFIX = "AzSeuche1"
local SNEEZE_PAUSE, ANSWER_WAIT = 6, 5
local MAX_LINK = 9999

local Net = { stats = { sent = 0, replies = 0, got = 0, secret = 0, asked = 0, found = 0 } }
ns.Net = Net
local stats, pending, lastFrom, lastSneeze = Net.stats, {}, {}, -SNEEZE_PAUSE

-- "Anna Muster-CAMWOWEU4Realm7" -> "Anna Muster"
function Net.ShowName(sender)
    local person = sender:match("^(%S+ %S+)%-.+$") or sender:match("^(.-)%-[^%-]*%d[^%-]*$") or sender
    return (person:gsub("[|%c]", ""))
end

local function post(msg, channel, target)
    local ok, code = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, channel, target)
    if not ok then return "error" end
    return Safe(code)
end

local function send(msg, target)
    local code = post(msg, "WHISPER", target)
    stats.code = code
    return code == nil or code == 0 or code == true, code
end

------------------------------------------------------------------ Wer hat das Addon auch?
local LOOK_WAIT, LOOK_GAP = 0.7, 2      -- kurz stehen bleiben auf dem Ziel, Abstand zwischen zwei Fragen
local ASK_AGAIN, KNOWN_FOR = 600, 1800  -- wer nicht antwortet, wird so lange in Ruhe gelassen
local SEARCH_PAUSE, SEARCH_WAIT = 30, 5
local known, askedAt, asks = {}, {}, {}
local lastAsk, lastSearch, looked = -LOOK_GAP, -SEARCH_PAUSE, 0

-- Der Server schreibt Namen anders als das Spiel, darum zählen nur die Buchstaben
local function key(name) return (name:gsub("[%s%p%c]+", "")) end

local function remember(name)
    if not known[key(name)] then stats.found = stats.found + 1 end
    known[key(name)] = GetTime()
    ns.UI.UpdateButton()
end

function Net.HasAddon(name)
    local t = name and known[key(name)]
    return t ~= nil and GetTime() - t < KNOWN_FOR
end

local function ask(entry)
    local nonce = tostring(ns.random(100000, 999999))
    asks[nonce] = entry
    stats.asked = stats.asked + 1
    C_Timer.After(SEARCH_WAIT, function() asks[nonce] = nil end)
    return "Q^" .. nonce
end

-- Nur Spieler der eigenen Seite: Bei der Gegenseite käme sonst bei jedem Anvisieren eine Fehlermeldung vom Server
function Net.Look()
    ns.UI.UpdateButton()
    looked = looked + 1
    local mine = looked
    C_Timer.After(LOOK_WAIT, function()
        if mine ~= looked or InCombatLockdown() then return end
        if Read(UnitExists, "target") ~= true or Read(UnitIsPlayer, "target") ~= true or Read(UnitIsUnit, "target", "player") then return end
        local side = Read(UnitFactionGroup, "target")
        if side == nil or side ~= Read(UnitFactionGroup, "player") then return end
        local name, now = ns.UnitFull("target"), GetTime()
        if not name or Net.HasAddon(name) or now - lastAsk < LOOK_GAP then return end
        if askedAt[key(name)] and now - askedAt[key(name)] < ASK_AGAIN then return end
        lastAsk, askedAt[key(name)] = now, now
        post(ask({ name = name }), "WHISPER", name)
    end)
end

function Net.Search()
    local wait = SEARCH_PAUSE - (GetTime() - lastSearch)
    if wait > 0 then return ns.Chat(L.WAIT:format(math.ceil(wait))) end
    lastSearch = GetTime()
    local names, seen = {}, {}
    local msg = ask({ names = names, seen = seen })
    if Read(IsInRaid) then post(msg, "RAID") elseif Read(IsInGroup) then post(msg, "PARTY") end
    if Read(IsInGuild) then post(msg, "GUILD") end
    stats.yell = post(msg, "YELL")
    ns.Chat(L.SEARCHING)
    C_Timer.After(SEARCH_WAIT, function()
        table.sort(names)
        ns.Chat(#names > 0 and L.FOUND:format(#names, table.concat(names, ", ")) or L.FOUND_NONE)
    end)
end

-- Antwortet nur, wer ansteckbar ist, und jedem höchstens alle paar Sekunden.
-- Fragt jemand eine ganze Gruppe, kommen die Antworten über zwei Sekunden verteilt.
local answered = {}
local function onQuestion(sender, nonce, whisper)
    if not nonce or not nonce:match("^%d%d%d%d%d%d$") or not ns.Options().infectable then return end
    local me, now = ns.UnitFull("player"), GetTime()
    if me and key(Net.ShowName(sender)) == key(me) then return end
    for who, t in pairs(answered) do if now - t > 60 then answered[who] = nil end end
    if answered[sender] and now - answered[sender] < 5 then return end
    answered[sender] = now
    if whisper then return post("I^" .. nonce, "WHISPER", sender) end
    C_Timer.After(math.random() * 2, function() post("I^" .. nonce, "WHISPER", sender) end)
end

local function onHere(sender, nonce)
    local a = asks[nonce or ""]
    if not a then return end
    local name = Net.ShowName(sender)
    remember(a.name or name)
    if a.names and not a.seen[sender] then
        a.seen[sender] = true
        a.names[#a.names + 1] = name
    end
end

------------------------------------------------------------------ Anniesen
function Net.Sneeze()
    if Read(UnitExists, "target") ~= true then return ns.Chat(L.NO_TARGET) end
    if Read(UnitIsUnit, "target", "player") then return ns.Chat(L.NOT_SELF) end
    local wait = SNEEZE_PAUSE - (GetTime() - lastSneeze)
    if wait > 0 then return ns.Chat(L.WAIT:format(math.ceil(wait))) end

    local isPlayer = Read(UnitIsPlayer, "target")
    if isPlayer == nil then return ns.Chat(L.UNREADABLE) end
    local a = ns.Selected()
    local name = ns.UnitFull("target")
    if isPlayer and not name then return ns.Chat(L.UNREADABLE) end

    lastSneeze = GetTime()
    ns.Emote("SNEEZE")
    ns.Effects.Sound("achoo")
    if not isPlayer then return ns.Touch("target") end
    ns.Lab.Player("target")
    local caught = ns.TouchPlayer("target", name)
    if not a then
        if not caught then ns.Chat(L.HEALTHY) end
        return
    end

    local nonce = tostring(ns.random(100000, 999999))
    pending[nonce] = { name = name, id = a.id, link = a.link }
    local sent, code = send(("S^%s^%d^%d^%s"):format(ns.VERSION, a.id, a.link, nonce), name)
    if not sent then
        pending[nonce] = nil
        return ns.Chat(L.CHAT_BLOCKED:format(name, tostring(code)))
    end
    stats.sent = stats.sent + 1
    C_Timer.After(ANSWER_WAIT, function()
        if pending[nonce] then
            pending[nonce] = nil
            ns.Chat(L.CHAT_SILENT:format(name))
        end
    end)
end

-- Nach einem abgewehrten Nieser hilft sofortiges Nachniesen nicht: gleicher Absender, gleiche Krankheit
local RESIST_PAUSE = 120
local resisted = {}

local function onSneeze(sender, id, link, nonce)
    id, link = tonumber(id), tonumber(link)
    local d = id and Diseases[id]
    if not d or not link or link < 1 or link > MAX_LINK or link % 1 ~= 0 then return end
    if not nonce or not nonce:match("^%d%d%d%d%d%d$") then return end
    -- Schutz vor Dauerniesern: höchstens alle paar Sekunden je Absender
    local now = GetTime()
    if lastFrom[sender] and now - lastFrom[sender] < SNEEZE_PAUSE - 2 then return end
    for who, t in pairs(lastFrom) do if now - t > 60 then lastFrom[who] = nil end end
    lastFrom[sender] = now
    remember(Net.ShowName(sender))

    local result = 4
    if ns.Options().infectable and ns.Streamer.Allowed(id, link, Net.ShowName(sender)) then
        local state = ns.CanCatch(id)
        result = state == "ok" and 1 or state == "has" and 2 or 3
        if result == 1 then
            local key = sender .. id
            for k, t in pairs(resisted) do if t <= now then resisted[k] = nil end end
            if resisted[key] or not ns.Jumps(id) then
                resisted[key] = resisted[key] or now + RESIST_PAUSE
                result = 5
            end
        end
    end
    send(("A^%d^%s"):format(result, nonce), sender)
    local name = Net.ShowName(sender)
    if result == 1 then
        ns.Effects.Sound("achoo")
        ns.Catch(id, "player", name, math.min(link + 1, MAX_LINK))
    elseif result == 5 then
        ns.Chat(L.CHAT_RESISTED:format(name, ns.Colored(d)))
    elseif result ~= 4 then
        ns.Chat(L.CHAT_SNEEZED:format(name, ns.Colored(d)))
    end
end

local ANSWERS = { L.CHAT_HIT, L.CHAT_HAS, L.CHAT_IMMUNE, L.CHAT_OFF, L.CHAT_RESIST }
local function onAnswer(result, nonce)
    local p = pending[nonce or ""]
    local text = ANSWERS[tonumber(result) or 0]
    if not p or not text then return end
    pending[nonce] = nil
    stats.replies = stats.replies + 1
    remember(p.name)
    ns.Chat(text:format(p.name, ns.Colored(Diseases[p.id])))
    if tonumber(result) == 1 then
        ns.CountGiven(p.id)
        -- Wer das entscheidende Glied weitergibt, hat die Pandemie ausgelöst
        local stage = ns.Spread(p.link + 1)
        if stage == ns.PANDEMIC and ns.Spread(p.link) < stage and ns.Alarm(p.id) then
            return ns.UI.Pandemic(Diseases[p.id], L.PANDEMIC_BY_YOU)
        end
        ns.Effects.Sound("coin")
    end
end

function Net.Receive(prefix, msg, dist, sender)
    prefix = Safe(prefix)
    if prefix ~= PREFIX then return end
    msg, dist, sender = Safe(msg), Safe(dist), Safe(sender)
    if type(msg) ~= "string" or type(sender) ~= "string" then
        stats.secret = stats.secret + 1
        return
    end
    local kind, a, b, c, d = strsplit("^", msg)
    if kind == "Q" then return onQuestion(sender, a, dist == "WHISPER") end
    if dist ~= "WHISPER" then return end
    if kind == "I" then return onHere(sender, a) end
    stats.got = stats.got + 1
    if kind == "S" then onSneeze(sender, b, c, d) elseif kind == "A" then onAnswer(a, b) end
end

function Net.Start()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    local f = CreateFrame("Frame")
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:SetScript("OnEvent", function(_, _, ...) Net.Receive(...) end)
end
