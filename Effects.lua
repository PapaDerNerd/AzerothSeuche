-- Azeroth-Seuche: Symptome auf dem Bildschirm
-- Bewegt nur eigene Bilder, nie Blizzards Fenster. Kein Blitzen, im Kampf ist alles aus.
local _, ns = ...
local L, Diseases = ns.L, ns.Diseases
local MEDIA = "Interface\\AddOns\\AzerothSeuche\\Media\\"
local E = {}
ns.Effects = E

local screen, slime, edge, cry, front
local germs = {}
local veil, tunnel
-- flow: Richtung der Keime, veil: Farbschleier (r, g, b, Deckkraft), dry: ohne Schleim
local FX = {
    sand = { flow = "side", veil = { 0.75, 0.5, 0.25, 0.14 }, dry = true },
    gust = { flow = "side", veil = { 0.8, 0.9, 1, 0.06 }, dry = true },
    frost = { flow = "down", veil = { 0.8, 0.92, 1, 0.12 }, dry = true },
    rain = { flow = "down", veil = { 0.2, 0.35, 0.6, 0.18 } },
    heat = { veil = { 1, 0.4, 0.1, 0.12 }, wave = 0.06 },
    fog = { flow = "side", veil = { 0.75, 0.8, 0.8, 0.26 }, wave = 0.06, dry = true },
    dark = { veil = { 0, 0, 0.05, 0.36 }, dry = true },
    tunnel = { veil = { 0.3, 0, 0, 0.12 }, tunnel = true, dry = true },
    drunk = { veil = { 0.9, 0.7, 0.2, 0.09 }, wave = 0.05 },
    spin = { veil = { 0.6, 0.5, 0.9, 0.08 }, wave = 0.05 },
}
local NONE = {}
-- Nur solange der Pandemie-Alarm läuft: roter Rand, und auf ganzer Breite regnet es Keime
local ALARM = { color = { 0.95, 0.12, 0.08 }, legend = true, cries = { "" },
    fx = { flow = "down", veil = { 0.8, 0.05, 0.02, 0.16 }, wave = 0.05, edge = 0.9, wide = true, dry = true } }
local GERMS, GERMS_WIDE = 10, 28
local fx = NONE
local ATTACK_EVERY, EMOTE_EVERY = 20, 60
local due = {}                   -- wann der nächste Anfall einer Krankheit frühestens kommt
local nextEmote = 0
local shown, strength, alpha, clock, nextCry, cryAge, preview

function E.Sound(name)
    if ns.Options().sound then pcall(PlaySoundFile, MEDIA .. name .. ".ogg", "SFX") end
end

local function current()
    if InCombatLockdown() then return end
    if preview then return type(preview) == "table" and preview or Diseases[preview] end
    local a = ns.Selected()
    return a and Diseases[a.id]
end

-- Anfangs alle 20 Sekunden, nach einer Minute seltener, nach fünf Minuten nur noch ab und zu
local function pause(d)
    local wait = ATTACK_EVERY
    for _, a in ipairs(ns.Active()) do
        if Diseases[a.id] == d then
            a.from = a.from or time()
            local age = time() - a.from
            if age >= 300 then wait = 90 + math.random() * 60
            elseif age >= 60 then wait = 40 + math.random() * 20 end
        end
    end
    if ns.Options().attacks == 0 then wait = math.max(wait, 45 + math.random() * 45) end
    return wait
end

-- Frisch angesteckt: Der erste Anfall kommt sofort
function E.Fresh(d) due[d] = nil end

local function resetGerm(g, first)
    local w, h = screen:GetWidth(), screen:GetHeight()
    -- nur am linken und rechten Rand, die Mitte bleibt frei
    g.x = math.random() * w * 0.16
    if math.random() < 0.5 then g.x = w - g.x end
    if fx.wide then g.x = math.random() * w end
    g.y = first and math.random() * h * 0.7 or -40
    if fx.flow == "down" then g.y = first and h * (0.3 + math.random() * 0.7) or h + 40
    elseif fx.flow == "side" then
        -- quer nur oben und unten
        g.x = first and math.random() * w or -40
        g.y = math.random() * h * 0.16
        if math.random() < 0.5 then g.y = h - g.y end
    end
    g.speed, g.phase, g.size = 25 + math.random() * 35, math.random() * 6, 18 + math.random() * 22
    if fx.icon then g.size = g.size + 16 end
    g.tex:SetSize(g.size, g.size)
end

local function say(d, text)
    cry:SetText(text or d.cries[math.random(#d.cries)])
    cry:SetTextColor(d.color[1], d.color[2], d.color[3])
    cryAge = 0
    front:SetFrameStrata(preview and "TOOLTIP" or "BACKGROUND")
    E.Sound(d.sound)
end

-- Anfall: Spruch und Ton für dich, auf Wunsch jede Minute auch ein Emote für alle.
-- Nie mit Ziel (sonst niest man Fremde an), nie im Kampf, Dungeon, in Verstohlenheit oder abwesend.
local function attack(d)
    say(d)
    ns.Senses.Fit(d)
    if ns.Options().attacks ~= 2 or GetTime() < nextEmote then return end
    if InCombatLockdown() or IsInInstance() then return end
    if ns.Read(UnitExists, "target") ~= false or ns.Read(IsStealthed) or ns.Read(UnitIsAFK, "player")
        or ns.Read(UnitIsDeadOrGhost, "player") then return end
    nextEmote = GetTime() + EMOTE_EVERY - 1
    ns.Emote(d.emote)
end

local function onUpdate(_, dt)
    clock = clock + dt
    local goal = shown and 1 or 0
    alpha = alpha + math.max(-dt, math.min(dt, goal - alpha))
    if alpha <= 0 and not shown then screen:Hide() return end
    screen:SetAlpha(alpha)
    slime:SetHeight(150 + math.sin(clock * 0.7) * 14)
    edge:SetAlpha((fx.edge or 0.55) * (strength == 2 and 1 or 0.55) + math.sin(clock * 1.1) * 0.07)
    if fx.veil then veil:SetAlpha(fx.veil[4] * (strength == 2 and 1 or 0.6) + (fx.wave or 0) * math.sin(clock * 0.8)) end
    local w, h = screen:GetWidth(), screen:GetHeight()
    for i, g in ipairs(germs) do
        local visible = i <= (strength ~= 2 and 4 or fx.wide and GERMS_WIDE or GERMS)
        g.tex:SetShown(visible)
        if visible then
            local a, sway = 0.6, math.sin(clock + g.phase) * 14
            if fx.flow == "down" then
                g.y = g.y - g.speed * 1.6 * dt
                if g.y < -40 then resetGerm(g) end
            elseif fx.flow == "swirl" then
                -- gleichmäßig verteilt am Bildschirmrand entlang, die Mitte bleibt frei
                local angle = clock * 0.22 + i * math.pi * 2 / (strength == 2 and GERMS or 4)
                g.x, g.y, sway = w * (0.5 + 0.45 * math.cos(angle)), h * (0.5 + 0.41 * math.sin(angle)), sway * 0.6
            elseif fx.flow == "side" then
                g.x = g.x + g.speed * 4 * dt
                if g.x > w + 40 then resetGerm(g) end
            else
                g.y = g.y + g.speed * dt
                if g.y > h * 0.75 then resetGerm(g) end
                a = math.max(0, 0.6 * (1 - g.y / (h * 0.75)))
            end
            if fx.icon then a = math.min(1, a * 1.4) end
            local side = fx.flow == "side"
            g.tex:SetPoint("CENTER", screen, "BOTTOMLEFT", g.x + (side and 0 or sway), g.y + (side and sway or 0))
            g.tex:SetAlpha(a)
        end
    end
    if cryAge then
        cryAge = cryAge + dt
        if cryAge > 3 then
            cryAge = nil
            cry:SetText("")
        else
            cry:SetPoint("CENTER", screen, "CENTER", math.sin(cryAge * 14) * 5 * math.max(0, 1 - cryAge), 170 + cryAge * 22)
            cry:SetAlpha(math.min(1, 3 - cryAge))
        end
    end
    if shown and clock >= nextCry then
        if preview then
            nextCry = clock + ATTACK_EVERY
            say(shown)
        else
            local wait = pause(shown)
            nextCry, due[shown] = clock + wait, GetTime() + wait
            attack(shown)
        end
    end
end

local function create()
    screen = CreateFrame("Frame", nil, UIParent)
    screen:SetAllPoints(UIParent)
    screen:SetFrameStrata("BACKGROUND")
    screen:EnableMouse(false)
    screen:Hide()
    veil = screen:CreateTexture(nil, "BACKGROUND", nil, -2)
    veil:SetAllPoints()
    veil:Hide()
    tunnel = screen:CreateTexture(nil, "BACKGROUND", nil, -1)
    tunnel:SetAllPoints()
    tunnel:SetTexture(MEDIA .. "tunnel")
    tunnel:Hide()
    edge = screen:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetTexture(MEDIA .. "edge")
    slime = screen:CreateTexture(nil, "BORDER")
    slime:SetPoint("TOPLEFT")
    slime:SetPoint("TOPRIGHT")
    slime:SetHeight(150)
    slime:SetTexture(MEDIA .. "slime")
    -- Der Spruch liegt bei der Vorführung über der offenen Akte
    front = CreateFrame("Frame", nil, screen)
    front:SetAllPoints()
    front:EnableMouse(false)
    cry = front:CreateFontString(nil, "OVERLAY")
    cry:SetFont(STANDARD_TEXT_FONT, 34, "OUTLINE")
    cry:SetPoint("CENTER", 0, 170)
    alpha, clock, nextCry = 0, 0, 0
    for i = 1, GERMS_WIDE do
        germs[i] = { tex = screen:CreateTexture(nil, "ARTWORK") }
        germs[i].tex:SetTexture(MEDIA .. "germ")
        resetGerm(germs[i], true)
    end
    screen:SetScript("OnUpdate", onUpdate)
end

function E.Shout(d, text)
    if not screen or not shown then return end
    local wait = pause(d)
    nextCry, due[d] = clock + wait, GetTime() + wait
    say(d, text)
end

function E.Update()
    if not screen then create() end
    strength = preview and math.max(1, ns.Options().effects) or ns.Options().effects
    local d = strength > 0 and current() or nil
    if d and d ~= shown then
        local r, g, b = d.color[1], d.color[2], d.color[3]
        slime:SetVertexColor(r, g, b, 0.85)
        edge:SetVertexColor(r, g, b)
        fx = type(d.fx) == "table" and d.fx or FX[d.fx or ""] or NONE
        slime:SetShown(not fx.dry)
        tunnel:SetShown(fx.tunnel == true)
        veil:SetShown(fx.veil ~= nil)
        if fx.veil then veil:SetColorTexture(fx.veil[1], fx.veil[2], fx.veil[3]) end
        for _, germ in ipairs(germs) do
            germ.tex:SetTexture(fx.icon and d.icon or MEDIA .. "germ")
            if fx.icon then germ.tex:SetVertexColor(1, 1, 1) else germ.tex:SetVertexColor(r, g, b) end
            resetGerm(germ, true)
        end
        -- Beim legendären Auftritt wartet der erste Spruch, bis das große Bild weg ist
        nextCry = clock + (d.legend and 8 or 2)
        -- Nach einem Kampf geht es dort weiter, wo es aufgehört hat
        if due[d] then nextCry = math.max(nextCry, clock + due[d] - GetTime()) end
    end
    shown = d
    if d then screen:Show() end
    ns.Senses.Update(d, strength)
end

-- Zeigt die Symptome ein paar Sekunden lang, ohne etwas zu speichern
local run = 0
-- id: Nummer oder eine ganze Krankheit (Vorführung einer legendären), seconds: Dauer
function E.Preview(id, seconds)
    local d = type(id) == "table" and id or Diseases[id]
    run = run + 1
    local mine = run
    preview = id
    E.Update()
    if d == id then nextCry = clock + 8
    else
        say(d)
        ns.Senses.Fit(d)
        nextCry = clock + 45
    end
    C_Timer.After(seconds or 7, function()
        if run ~= mine then return end
        preview = nil
        E.Update()
    end)
end

function E.Alarm(seconds) E.Preview(ALARM, seconds) end
