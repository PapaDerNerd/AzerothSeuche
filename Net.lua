-- Azeroth-Seuche: Anniesen und Antworten
-- Alles läuft als unsichtbare Addon-Nachricht per Flüstern an genau einen Spieler.
-- Ausnahme ist die Seuchenkarte (G und H), siehe Map.lua.
--   S^Version^Krankheit^Kettenglied^Kennung   ich niese dich an
--   A^Ergebnis^Kennung                        1 angesteckt, 2 hat es schon, 3 immun, 4 will nicht, 5 abgewehrt
--   Q^Kennung                                 hast du das Addon auch? (Flüstern, Gruppe oder Gilde)
--   I^Kennung                                 ja, und ich bin ansteckbar (immer per Flüstern zurück)
-- Es wird nie Text von anderen übernommen, nur Zahlen. Der Name kommt vom Server.
local _, ns = ...
local L, Diseases, Safe, Read = ns.L, ns.Diseases, ns.Safe, ns.Read
local PREFIX = "AzSeuche1"
local SNEEZE_PAUSE, ANSWER_WAIT = 6, 5
local MAX_LINK = 9999

local Net = { stats = { sent = 0, replies = 0, got = 0, secret = 0, asked = 0, found = 0,
    -- Anvisiert oder unter der Maus: gesehen, nicht lesbar, Gegenseite, schon gefragt
    hover = 0, blind = 0, side = 0, again = 0 } }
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

Net.Post = post

local function send(msg, target)
    local code = post(msg, "WHISPER", target)
    stats.code = code
    return code == nil or code == 0 or code == true, code
end

------------------------------------------------------------------ Wer hat das Addon auch?
local LOOK_WAIT, ASK_GAP = 0.7, 1.2     -- kurz stehen bleiben auf dem Ziel, Abstand zwischen zwei Fragen
local ASK_AGAIN, KNOWN_FOR = 600, 1800  -- wer nicht antwortet, wird so lange in Ruhe gelassen
local SEARCH_PAUSE, SEARCH_WAIT = 30, 5
local MAX_QUEUE = 15
local known, askedAt, asks, queue = {}, {}, {}, {}
local lastSearch, looked, asking = -SEARCH_PAUSE, 0, false

-- Der Server schreibt Namen anders als das Spiel, darum zählen nur die Buchstaben
local function key(name) return (name:gsub("[%s%p%c]+", "")) end

function Net.HasAddon(name)
    local k = name and known[key(name)]
    return k ~= nil and GetTime() - k.at < KNOWN_FOR
end

local function addLine(tooltip)
    tooltip:AddLine(L.HOVER, 0.4, 1, 0.3)
    tooltip:Show()
end

local function remember(name)
    local fresh = not Net.HasAddon(name)
    if not known[key(name)] then stats.found = stats.found + 1 end
    known[key(name)] = { at = GetTime(), name = name }
    ns.UI.UpdateButton()
    -- Die Antwort kam, während die Maus noch auf ihm steht
    local over = fresh and Read(UnitIsPlayer, "mouseover") == true and ns.UnitFull("mouseover")
    if over and key(over) == key(name) and GameTooltip:IsShown() then addLine(GameTooltip) end
end

local function ask(entry)
    local nonce = tostring(ns.random(100000, 999999))
    asks[nonce] = entry
    stats.asked = stats.asked + 1
    C_Timer.After(SEARCH_WAIT, function() asks[nonce] = nil end)
    return "Q^" .. nonce
end

-- Der Server bremst Addons, die zu viel auf einmal schicken. Darum geht es schön der Reihe nach.
local function nextQuestion()
    local name = table.remove(queue, 1)
    if not name or InCombatLockdown() then
        asking, queue = false, {}
        return
    end
    asking = true
    local code = post(ask({ name = name }), "WHISPER", name)
    stats.askCode = code
    -- Kam die Frage nicht raus, darf man es beim nächsten Mal noch einmal versuchen
    if code ~= nil and code ~= 0 and code ~= true then askedAt[key(name)] = nil end
    C_Timer.After(ASK_GAP, nextQuestion)
end

-- Nur Spieler der eigenen Seite: Bei der Gegenseite käme sonst jedes Mal eine Fehlermeldung vom Server
local function askUnit(unit, first)
    if InCombatLockdown() then return end
    if Read(UnitExists, unit) == false then return end
    local isPlayer = Read(UnitIsPlayer, unit)
    if isPlayer == false or Read(UnitIsUnit, unit, "player") then return end
    stats.hover = stats.hover + 1
    local side, name, now = Read(UnitFactionGroup, unit), ns.UnitFull(unit), GetTime()
    if not isPlayer or side == nil or not name then stats.blind = stats.blind + 1 return end
    if side ~= Read(UnitFactionGroup, "player") then stats.side = stats.side + 1 return end
    if Net.HasAddon(name) or #queue >= MAX_QUEUE then return end
    local k = key(name)
    if askedAt[k] and now - askedAt[k] < ASK_AGAIN then stats.again = stats.again + 1 return end
    askedAt[k] = now
    table.insert(queue, first and 1 or #queue + 1, name)
    if not asking then nextQuestion() end
end

function Net.Look()
    ns.UI.UpdateButton()
    looked = looked + 1
    local mine = looked
    C_Timer.After(LOOK_WAIT, function() if mine == looked then askUnit("target", true) end end)
end

function Net.Hover() askUnit("mouseover") end

local function onTooltip(tooltip)
    if tooltip ~= GameTooltip or Read(UnitIsPlayer, "mouseover") ~= true then return end
    if Net.HasAddon(ns.UnitFull("mouseover")) then tooltip:AddLine(L.HOVER, 0.4, 1, 0.3) end
end

-- Zeigt auch, wen man in der letzten halben Stunde schon gefunden hat.
-- Eine Suche im Umkreis ("YELL") lehnt WoW Forever ab, geprüft am 01.01.2027.
function Net.Search()
    local wait = SEARCH_PAUSE - (GetTime() - lastSearch)
    if wait > 0 then return ns.Chat(L.WAIT:format(math.ceil(wait))) end
    lastSearch = GetTime()
    local raid, group, guild = Read(IsInRaid), Read(IsInGroup), Read(IsInGuild)
    if group or guild then
        local msg = ask({})
        if raid then post(msg, "RAID") elseif group then post(msg, "PARTY") end
        if guild then post(msg, "GUILD") end
        ns.Chat(L.SEARCHING)
    end
    C_Timer.After(group and SEARCH_WAIT or guild and SEARCH_WAIT or 0, function()
        local names = {}
        for _, k in pairs(known) do if Net.HasAddon(k.name) then names[#names + 1] = k.name end end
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
    if a and (not a.name or key(a.name) == key(Net.ShowName(sender))) then remember(a.name or Net.ShowName(sender)) end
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
-- Zählt nur, wenn die Antwort wirklich vom Angeniesten kommt
local function onAnswer(sender, result, nonce)
    local p = pending[nonce or ""]
    local text = ANSWERS[tonumber(result) or 0]
    if not p or not text or key(p.name) ~= key(Net.ShowName(sender)) then return end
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
    local kind, a, b, c, d, e = strsplit("^", msg)
    if kind == "G" or kind == "H" then
        if dist == "CHANNEL" then ns.Map.Receive(kind, a, b, c, d, e) end
        return
    end
    if kind == "Q" then return onQuestion(sender, a, dist == "WHISPER") end
    if dist ~= "WHISPER" then return end
    if kind == "I" then return onHere(sender, a) end
    stats.got = stats.got + 1
    if kind == "S" then onSneeze(sender, b, c, d) elseif kind == "A" then onAnswer(sender, a, b) end
end

function Net.Start()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    local f = CreateFrame("Frame")
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:SetScript("OnEvent", function(_, _, ...) Net.Receive(...) end)
    if TooltipDataProcessor and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, onTooltip)
    elseif GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", onTooltip)
    end
end
