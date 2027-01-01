-- Azeroth-Seuche: ärztliche Anordnungen
-- Das Addon kann nichts erzwingen, es schaut nur zu. Im Kampf, auf Flugrouten, als Geist
-- und abwesend ruht die Anordnung: kein Fortschritt, aber auch keine Verwarnung.
local _, ns = ...
local L, Diseases, Read = ns.L, ns.Diseases, ns.Read

local Doctor = {}
ns.Doctor = Doctor

local STEP = 0.25
local WALK_SPEED = 3.2          -- Gehen sind 2,5 Meter pro Sekunde, Laufen 7
local GRACE = 2                 -- so lange darf man zu schnell sein, bevor es eine Verwarnung gibt
local STRIKE_PAUSE = 6          -- Zeit zum Umschalten nach einer Verwarnung
local MAX_STRIKES = 2
local EXPIRES = 1200            -- danach verfällt die Anordnung ohne Strafe
local OFFER_TIME, FIRST_VISIT, NEXT_VISIT = 45, 60, 300
local MISSED_VISIT = 60         -- wer das Angebot nur übersieht, wartet kürzer
local PENALTY = 300
local BOTCH_CHANCE = 0.10       -- gescheiterte Behandlung löst die Mutation aus

local offer, offerTill, visitAt, autoAt = nil, 0, 0, nil
local tooFast, quietTill, jumped = 0, 0, false

local function speed() return Read(GetUnitSpeed, "player") or 0 end
local function mounted() return Read(IsMounted) == true end

-- check liefert: Fortschritt in dieser Runde, Verstoß
Doctor.Orders = {
    WALK = { goal = 120, check = function()
        local v = speed()
        if v > WALK_SPEED then tooFast = tooFast + STEP else tooFast = 0 end
        return v > 0 and v <= WALK_SPEED and STEP or 0, tooFast >= GRACE
    end },
    JUMP = { goal = 240, check = function()
        local bad = jumped
        jumped = false
        return speed() > 0 and STEP or 0, bad
    end },
    MOUNT = { goal = 300, fits = function() return ns.Me().rides end, check = function()
        return speed() > 0 and not mounted() and STEP or 0, mounted()
    end },
    REST = { goal = 60, check = function() return Read(IsResting) == true and STEP or 0, false end },
    -- Nur bei Hakkars Andenken: draußen bleiben. In der Stadt geht es bloß nicht weiter.
    QUARANTINE = { goal = 180, check = function() return Read(IsResting) == false and STEP or 0, false end },
    WAVE = { goal = 3, count = true, check = function() return 0, false end },
}
local LIST = { "WALK", "JUMP", "MOUNT", "REST", "WAVE" }

function Doctor.Current() return ns.Me().order end
function Doctor.Pending() return offer end

local function active(id)
    for _, a in ipairs(ns.Active()) do if a.id == id then return a end end
end

local function walkKey()
    local key = Read(GetBindingKey, "TOGGLERUN")
    return key and Read(GetBindingText, key) or key or L.NO_KEY
end

function Doctor.Text(kind)
    local text = L.ORDERS[kind]
    return kind == "WALK" and text:format(walkKey()) or text
end

local function show() ns.UI.UpdateOrder() ns.Changed() end

------------------------------------------------------------------ Angebot
local function makeOffer()
    local a = ns.Selected()
    if not a or Doctor.Current() then return end
    local pool, me = {}, ns.Me()
    for _, kind in ipairs(LIST) do
        local o = Doctor.Orders[kind]
        if kind ~= me.lastOrder and (not o.fits or o.fits()) then pool[#pool + 1] = kind end
    end
    if a.id == ns.MUTATION then pool = { "QUARANTINE" } end
    offer = { kind = pool[ns.random(#pool)], id = a.id }
    offerTill = GetTime() + OFFER_TIME
    show()
end

function Doctor.Visit()
    if #ns.Active() == 0 then return ns.Chat(L.NOTHING) end
    if Doctor.Current() then return ns.Chat(L.DOC_BUSY) end
    if offer then return end
    local wait = visitAt - GetTime()
    if wait > 0 then return ns.Chat(L.DOC_WAIT:format(math.ceil(wait / 60))) end
    if InCombatLockdown() then return ns.Chat(L.DOC_COMBAT) end
    makeOffer()
end

-- Nach einer Ansteckung meldet sich der Arzt einmal von selbst
function Doctor.Expect() autoAt = GetTime() + FIRST_VISIT end

function Doctor.Decline()
    offer = nil
    visitAt = GetTime() + NEXT_VISIT
    show()
end

local function missed()
    offer = nil
    visitAt = GetTime() + MISSED_VISIT
    show()
end

function Doctor.Accept()
    if not offer then return end
    if not active(offer.id) then offer = nil return show() end
    local me = ns.Me()
    me.order = { kind = offer.kind, id = offer.id, done = 0, strikes = 0, start = time(), names = {} }
    me.lastOrder = offer.kind
    offer, tooFast, jumped = nil, 0, false
    quietTill = GetTime() + STRIKE_PAUSE
    show()
end

------------------------------------------------------------------ Ausgang
local function finish(title, text, color)
    local me = ns.Me()
    local d = Diseases[me.order.id]
    me.order = nil
    visitAt = GetTime() + NEXT_VISIT
    ns.Chat(title .. " " .. text)
    ns.UI.Notice(d.icon, title, L.DOCTOR, text, color)
    show()
end

local function success(order)
    local a, r = active(order.id), ns.Record(order.id)
    if a then a.till = time() + math.floor(math.max(0, a.till - time()) / 2) end
    if r then r.stamps = (r.stamps or 0) + 1 end
    ns.DB().stamps = (ns.DB().stamps or 0) + 1
    ns.Effects.Sound("coin")
    finish(L.DOC_GOOD, L.DOC_GOOD_TEXT, { 0.3, 0.9, 0.35 })
    ns.Lab.Stamped()
end

local function strike(order)
    order.strikes = order.strikes + 1
    tooFast, jumped = 0, false
    quietTill = GetTime() + STRIKE_PAUSE
    ns.Effects.Sound("groan")
    local scold = L.SCOLD[order.kind]
    if order.strikes < MAX_STRIKES then
        ns.Chat(L.DOC_STRIKE .. " " .. scold)
        ns.UI.Notice(Diseases[order.id].icon, L.DOC_STRIKE, L.DOCTOR, scold, { 1, 0.6, 0.15 })
        return show()
    end
    -- Höchstens doppelt so lang krank wie normal
    local a = active(order.id)
    if a then a.till = math.min(math.max(a.till, time()) + PENALTY, time() + Diseases[a.id].minutes * 120) end
    finish(L.DOC_BAD, scold .. " " .. L.DOC_BAD_TEXT, { 1, 0.25, 0.2 })
    -- Allein hat man fast nie zwei Krankheiten zugleich, darum gibt es die Mutation auch hier
    if a and ns.Options().infectable and ns.CanCatch(ns.MUTATION) == "ok" and ns.random() < BOTCH_CHANCE then
        ns.Chat(L.DOC_BOTCH)
        ns.Catch(ns.MUTATION, "mutation")
    end
end

function Doctor.Paused()
    return InCombatLockdown() or Read(UnitOnTaxi, "player") == true or Read(UnitIsDeadOrGhost, "player") == true
        or Read(UnitIsAFK, "player") == true
end

local function tick()
    local me, now = ns.Me(), GetTime()
    if mounted() then me.rides = true end
    if offer and (now > offerTill or not active(offer.id)) then missed() end
    if autoAt and now >= autoAt and not InCombatLockdown() and not IsInInstance() then
        autoAt = nil
        if not offer and now >= visitAt then makeOffer() end
    end

    local order = me.order
    if not order then return end
    if not active(order.id) or time() - order.start > EXPIRES or not Doctor.Orders[order.kind] then
        return finish(L.DOC_OVER, L.DOC_OVER_TEXT, { 0.8, 0.8, 0.8 })
    end
    if Doctor.Paused() then
        tooFast, jumped = 0, false
    else
        local o = Doctor.Orders[order.kind]
        local more, bad = o.check()
        if bad and now >= quietTill then return strike(order) end
        order.done = order.done + more
        if order.done >= o.goal then return success(order) end
    end
    ns.UI.UpdateOrder()
end

------------------------------------------------------------------ Beobachten
local function onJump()
    if not Read(IsSwimming) then jumped = true end
end

-- DoEmote ruft in Forever selbst PerformEmote auf, ein Winken kommt also doppelt an
local waveName, waveAt = nil, 0
local function onEmote(token)
    local order = Doctor.Current()
    if not order or order.kind ~= "WAVE" then return end
    token = ns.Safe(token)
    if type(token) ~= "string" or token:upper() ~= "WAVE" or Doctor.Paused() then return end
    if Read(UnitIsPlayer, "target") ~= true or Read(UnitIsUnit, "target", "player") then return end
    local name = ns.UnitFull("target")
    if not name then return end
    local again = name == waveName and GetTime() - waveAt < 1
    waveName, waveAt = name, GetTime()
    if again then return end
    if order.names[name] then return ns.Chat(L.WAVE_AGAIN:format(name)) end
    order.names[name] = true
    order.done = order.done + 1
end

------------------------------------------------------------------ Heilzauber
-- Forever meldet nur, dass man geheilt wird, nicht von wem und womit. Darum:
-- * Kurz nach eigenen Zaubern, Tränken und Verbänden zählt eine Heilung als selbst gemacht.
-- * Den Namen gibt es nur, wenn genau ein Spieler in der Nähe gerade etwas Hilfreiches gezaubert hat.
--   Heilung über Zeit wirkt später, darum zählt notfalls auch ein Zauber der letzten 15 Sekunden.
local OWN_BLOCK, HIDDEN_BLOCK, CAST_WINDOW, HOT_WINDOW, HEAL_PAUSE, CALM = 20, 3, 2, 15, 10, 5
Doctor.heals = { seen = 0, own = 0, cured = 0 }
local heals, helpers = Doctor.heals, {}
local ownTill, healAt, foughtAt, checking = 0, -HEAL_PAUSE, -CALM, false

local function onCast(unit, spell)
    unit, spell = ns.Safe(unit), ns.Safe(spell)
    if type(unit) ~= "string" then return end
    local now = GetTime()
    if unit == "player" then
        if not spell then ownTill = math.max(ownTill, now + HIDDEN_BLOCK)
        elseif Read(C_Spell.IsSpellHarmful, spell) ~= true then ownTill = math.max(ownTill, now + OWN_BLOCK) end
        return
    end
    if not spell or #ns.Active() == 0 or Read(C_Spell.IsSpellHelpful, spell) ~= true then return end
    if Read(UnitIsPlayer, unit) ~= true or Read(UnitIsUnit, unit, "player") ~= false then return end
    local name = ns.UnitFull(unit)
    if name then helpers[name] = now end
end

local function healerName()
    local recent, late, manyLate
    for name, t in pairs(helpers) do
        local age = GetTime() - t
        if age > HOT_WINDOW then helpers[name] = nil
        elseif age <= CAST_WINDOW then
            if recent then return nil end
            recent = name
        else
            manyLate = late ~= nil
            late = name
        end
    end
    return recent or not manyLate and late or nil
end

local function resolveHeal()
    checking = false
    local now = GetTime()
    if now < ownTill then heals.own = heals.own + 1 return end
    if InCombatLockdown() or IsInInstance() or now - foughtAt < CALM or now - healAt < HEAL_PAUSE then return end
    local a = ns.Selected()
    if not a then return end
    healAt = now
    local d, r, name = Diseases[a.id], ns.Record(a.id), healerName()
    -- Ohne Namen lieber keinen als den vom letzten Mal
    if r then r.healer = name end
    heals.cured = heals.cured + 1
    local text = L.HEALED_BY:format(name or L.HEALER)
    ns.EndDisease(a.id)
    ns.Effects.Sound("coin")
    ns.Chat(L.CHAT_CURED:format(ns.Colored(d)) .. " " .. text:gsub("\n", " "))
    ns.UI.Notice(d.icon, L.HEALED, d.name, text, { 0.3, 0.9, 0.35 })
end

local function onHeal(kind)
    if ns.Safe(kind) ~= "HEAL" then return end
    heals.seen = heals.seen + 1
    -- Kurz warten, die Meldung zum Zauber kann nach der Heilung kommen
    if checking then return end
    checking = true
    C_Timer.After(0.4, resolveHeal)
end

function Doctor.Start()
    local f = CreateFrame("Frame")
    f:RegisterUnitEvent("UNIT_COMBAT", "player")
    f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    f:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, event, unit, a, b)
        if event == "UNIT_COMBAT" then onHeal(a)
        elseif event == "PLAYER_REGEN_ENABLED" then foughtAt = GetTime()
        else onCast(unit, b) end
    end)
    if JumpOrAscendStart then hooksecurefunc("JumpOrAscendStart", onJump) end
    if DoEmote then hooksecurefunc("DoEmote", onEmote) end
    if C_ChatInfo.PerformEmote then hooksecurefunc(C_ChatInfo, "PerformEmote", onEmote) end
    C_Timer.NewTicker(STEP, tick)
    ns.UI.UpdateOrder()
end
