-- Azeroth-Seuche: Kamera und Doppelbilder
-- Echte Trunkenheit vergibt nur der Server. Hier schwankt stattdessen die Kamera, sonst nichts.
-- Nur wenn "Kamera" eingeschaltet ist, nie im Kampf, und vorher gemerkte Werte kommen immer zurück,
-- spätestens beim Abmelden oder beim nächsten Start.
local _, ns = ...
local Read = ns.Read
local S = {}
ns.Senses = S

local SHOULDER, HEAD, CENTERED = "test_cameraOverShoulder", "test_cameraHeadMovementStrength", "CameraKeepCharacterCentered"
local mode, clock, fade, spinning, direction = nil, 0, 0, 0, 1
local frame, doubles, doubled

local function get(name) return Read(C_CVar.GetCVar, name) end
local function set(name, value) return (pcall(C_CVar.SetCVar, name, tostring(value))) end

local function remember()
    local db = ns.DB()
    db.camera = db.camera or {}
    for _, name in ipairs({ SHOULDER, HEAD, CENTERED }) do
        if db.camera[name] == nil then db.camera[name] = get(name) end
    end
end

-- Verändert nur, was sich vorher merken ließ
local function change(name, value)
    local saved = ns.DB().camera
    return saved ~= nil and saved[name] ~= nil and set(name, value)
end

local function same(a, b)
    a, b = tonumber(a) or a, tonumber(b) or b
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.001 end
    return a == b
end

local function restore()
    local db = ns.DB()
    if not db or not db.camera then return end
    -- Was sich nicht zurückstellen ließ, bleibt gemerkt und kommt beim nächsten Mal dran
    for name, value in pairs(db.camera) do
        if set(name, value) and same(get(name), value) then db.camera[name] = nil end
    end
    if next(db.camera) == nil then db.camera = nil end
end

local function stopSpin()
    if spinning <= 0 then return end
    spinning = 0
    pcall(MoveViewRightStop)
    pcall(MoveViewLeftStop)
end

local function stopAll()
    mode, fade = nil, 0
    stopSpin()
    restore()
    if frame then frame:Hide() end
end
S.Stop = stopAll

local function onUpdate(_, dt)
    clock = clock + dt
    if spinning > 0 then
        spinning = spinning - dt
        if spinning <= 0 or (Read(GetUnitSpeed, "player") or 0) > 0 then
            spinning = math.max(spinning, 0.001)
            stopSpin()
        end
    end
    if mode == "sway" or fade > 0 then
        -- weich ein- und ausblenden, damit nichts ruckt
        fade = math.max(0, math.min(1, fade + (mode == "sway" and dt or -dt) / 2))
        change(SHOULDER, ("%.3f"):format(fade * (math.sin(clock * 0.9) * 1.1 + math.sin(clock * 0.37) * 0.7)))
    end
    if not mode and fade <= 0 and spinning <= 0 then stopAll() end
end

local function showDoubles(on)
    if on == doubled then return end
    doubled = on
    if on and not doubles then
        doubles = {}
        for i = 1, 2 do
            local ok, m = pcall(CreateFrame, "PlayerModel", nil, UIParent)
            if not ok then break end
            m:SetSize(260, 420)
            m:SetPoint("BOTTOM", UIParent, "BOTTOM", i == 1 and -430 or 430, 150)
            m:SetFrameStrata("BACKGROUND")
            m:EnableMouse(false)
            m:SetAlpha(0.4)
            doubles[i] = m
        end
    end
    for _, m in ipairs(doubles or {}) do
        m:SetShown(on)
        if on then
            pcall(m.SetUnit, m, "player")
            pcall(m.SetAnimation, m, 69)
        end
    end
end

-- d: gerade sichtbare Krankheit oder nil, strength: Stärke der Symptome
function S.Update(d, strength)
    local fx = d and d.fx
    showDoubles(fx == "drunk" and strength == 2 and not InCombatLockdown())
    local wanted = fx == "drunk" and ns.Options().camera and "sway" or nil
    if InCombatLockdown() then return stopAll() end
    if wanted and mode ~= wanted then
        remember()
        -- Diese Voreinstellung hält die Figur in der Mitte und würde das Schwanken aufheben
        change(CENTERED, 0)
        S.works = change(SHOULDER, "0.010") and tonumber(get(SHOULDER) or "") == 0.01
        change(HEAD, 1)
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnUpdate", onUpdate)
        end
        frame:Show()
    end
    mode = wanted
end

-- Bei einem Schwindelanfall dreht sich die Kamera kurz, nur im Stehen
function S.Fit(d)
    if d.fx ~= "spin" or not ns.Options().camera or InCombatLockdown() or spinning > 0 then return end
    if (Read(GetUnitSpeed, "player") or 0) > 0 then return end
    local start = direction > 0 and MoveViewRightStart or MoveViewLeftStart
    direction = -direction
    if not start or not pcall(start, 0.05) then return end
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnUpdate", onUpdate)
    end
    spinning = 3
    frame:Show()
end

function S.Start()
    restore()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGOUT")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent", stopAll)
end
