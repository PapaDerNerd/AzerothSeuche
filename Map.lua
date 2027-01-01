-- Azeroth-Seuche: Die Seuchenkarte
-- Ein Keim zeigt nur, WO sich jemand angesteckt hat und WOMIT. Kein Name, kein Charakter, keine Uhrzeit.
-- Er bleibt am Ort der Ansteckung stehen und verschwindet mit der Heilung. Geteilt wird über einen unsichtbaren Kanal:
--   G^Krankheit^Karte^x^y^Kennung   neuer Keim, der Ort auf ganze Prozent der Karte gerundet
--   H^Kennung                       dieser Keim ist geheilt
-- Alle Gebiete nutzen denselben Kanal. Ein Kanal je Gebiet würde über die Kanalliste verraten, wer gerade wo ist.
local _, ns = ...
local L, Diseases, Safe, Read = ns.L, ns.Diseases, ns.Safe, ns.Read
local MEDIA = "Interface\\AddOns\\AzerothSeuche\\Media\\"
local CHANNEL = "AzSeucheKarte"
local JOIN_WAIT, JOIN_TRIES, RETRY = 15, 5, 10   -- erst nach den Kanälen des Spiels, damit deren Nummern bleiben
local MAX_GERMS, MAX_PER_MINUTE = 200, 60

local Map = { stats = { sent = 0, got = 0 } }
ns.Map = Map
local stats = Map.stats
local germs, count = {}, 0      -- Keime der anderen, nur im Arbeitsspeicher
local pins, button = {}, nil
local minute, inMinute = 0, 0

------------------------------------------------------------------ Kanal
local function channel()
    local id = Read(GetChannelName, CHANNEL)
    return type(id) == "number" and id > 0 and id or nil
end
Map.Channel = channel

local function join(try)
    if not ns.Options().mapShare or channel() or not JoinTemporaryChannel then return end
    pcall(JoinTemporaryChannel, CHANNEL)
    if try < JOIN_TRIES then C_Timer.After(RETRY, function() join(try + 1) end) end
end

local function post(msg, again)
    if not ns.Options().mapShare then return end
    local id = channel()
    stats.code = id and ns.Net.Post(msg, "CHANNEL", id) or not id and "-" or nil
    if stats.code == 0 or stats.code == true then
        stats.sent = stats.sent + 1
    elseif not again then
        C_Timer.After(RETRY, function() post(msg, true) end)
    end
end

------------------------------------------------------------------ Eigene Keime
local function position()
    if Read(IsInInstance) then return end
    local map = Read(C_Map.GetBestMapForUnit, "player")
    local pos = map and Read(C_Map.GetPlayerMapPosition, map, "player")
    if type(pos) ~= "table" then return end
    local x, y = Safe(pos.x), Safe(pos.y)
    if type(x) ~= "number" or type(y) ~= "number" or x < 0 or x > 1 or y < 0 or y > 1 or x + y == 0 then return end
    return map, math.floor(x * 100 + 0.5), math.floor(y * 100 + 0.5)
end

-- a: Eintrag aus ns.Active(). Der Ort hängt am Eintrag und verschwindet mit ihm.
function Map.Caught(a)
    local map, x, y = position()
    if not map then return end
    a.map, a.x, a.y, a.germ = map, x, y, tostring(math.random(100000, 999999))
    if ns.Options().infectable then
        local germ = a.germ
        post(("G^%d^%d^%d^%d^%s"):format(a.id, map, x, y, germ))
    end
    Map.Refresh()
end

function Map.Cured(a)
    if a.germ then post("H^" .. a.germ) end
    Map.Refresh()
end

------------------------------------------------------------------ Keime der anderen
local function whole(v, low, high)
    v = tonumber(v)
    return v and v % 1 == 0 and v >= low and v <= high and v or nil
end

local function isMine(germ)
    for _, a in ipairs(ns.Active()) do if a.germ == germ then return true end end
end

-- Der Absender wird gar nicht erst entgegengenommen
function Map.Receive(kind, a, b, c, d, e)
    if not ns.Options().mapShare then return end
    if kind == "H" then
        if a and germs[a] then germs[a], count = nil, count - 1 Map.Refresh() end
        return
    end
    local id, map, x, y = whole(a, 1, 99999), whole(b, 1, 999999), whole(c, 0, 100), whole(d, 0, 100)
    if not id or not Diseases[id] or not map or not x or not y or not e or not e:match("^%d%d%d%d%d%d$") then return end
    if germs[e] or isMine(e) or count >= MAX_GERMS then return end
    local now = GetTime()
    if now - minute > 60 then minute, inMinute = now, 0 end
    inMinute = inMinute + 1
    if inMinute > MAX_PER_MINUTE then return end
    stats.got = stats.got + 1
    germs[e], count = { id = id, map = map, x = x, y = y, germ = e, till = now + Diseases[id].minutes * 60 }, count + 1
    Map.Refresh()
end

function Map.Tick()
    local now, changed = GetTime(), false
    for k, g in pairs(germs) do
        if g.till <= now then germs[k], count, changed = nil, count - 1, true end
    end
    if changed then Map.Refresh() end
end

function Map.Count() return count end

------------------------------------------------------------------ OpenMap
-- Zeigt ganz Azeroth nahtlos in einer Ansicht. Alles läuft über die offizielle Schnittstelle OpenMapAPI.
local function openMap()
    local api = OpenMapAPI
    if type(api) == "table" and api.major == 1 and api.IsStitched and api.WorldFromMap and api.MapFromWorld then return api end
end

-- Der Ort auf OpenMaps Karte, auch außerhalb des Gebiets, das gerade darunter liegt (kleiner 0, größer 1)
local function onOpenMap(g, shown)
    local api = openMap()
    if not api or not api.IsStitched() then return end
    local u, v = api.WorldFromMap(g.map, g.x / 100, g.y / 100)
    if u and v then return api.MapFromWorld(shown, u, v) end
end

-- Keime gehören über das Kartenbild, auch über das von OpenMap
local function pinLevel(canvas)
    local level, api = canvas:GetFrameLevel() + 2100, openMap()
    local art = api and api.ArtTopLevel and api.ArtTopLevel()
    if type(art) == "number" and art + 10 > level then level = art + 10 end
    return math.min(level, 9900)
end

local function refreshSwitch()
    local api = openMap()
    if api and api.RefreshMenuToggles then pcall(api.RefreshMenuToggles) end
end

local function joinOpenMap()
    local api = openMap()
    if not api then return end
    if api.RegisterCallback then
        for _, event in ipairs({ "OpenMap_StitchedChanged", "OpenMap_ViewChanged", "OpenMap_Showing" }) do
            pcall(api.RegisterCallback, "AzerothSeuche", event, function() Map.Refresh() end)
        end
    end
    if api.RegisterMenuToggle then
        local ok, err = pcall(api.RegisterMenuToggle, "AzerothSeuche", { id = "map", label = L.MAP, icon = MEDIA .. "icon",
            get = function() return ns.Options().mapShow end,
            set = function(on)
                ns.Options().mapShow = on and true or false
                Map.Refresh()
            end,
            onRightClick = function() Map.ToggleShare() end, rightClickTip = L.MAP_SHARE })
        if not ok then stats.error = tostring(err) end
    end
    Map.openMap = true
end

------------------------------------------------------------------ Anzeige auf der Weltkarte
-- Auf Karten, in denen das Gebiet nur ein Teil ist (Kontinent), wird umgerechnet
local function place(g, shown)
    local x, y = onOpenMap(g, shown)
    if x and y then return x, y end
    if g.map == shown then return g.x / 100, g.y / 100 end
    if not C_Map.GetMapRectOnMap then return end
    local ok, x1, x2, y1, y2 = pcall(C_Map.GetMapRectOnMap, g.map, shown)
    x1, x2, y1, y2 = Safe(x1), Safe(x2), Safe(y1), Safe(y2)
    if not ok or not (x1 and x2 and y1 and y2) or x2 <= x1 or y2 <= y1 or x1 < 0 or x2 > 1 or y1 < 0 or y2 > 1 then return end
    return x1 + (x2 - x1) * g.x / 100, y1 + (y2 - y1) * g.y / 100
end

local function newPin(canvas)
    local p = CreateFrame("Frame", nil, canvas)
    p:SetSize(34, 34)
    p.tex = p:CreateTexture(nil, "ARTWORK")
    p.tex:SetAllPoints()
    -- Weißer Keim mit schwarzem Rand: Beim Einfärben bleibt der Rand schwarz
    p.tex:SetTexture(MEDIA .. "mapgerm")
    p:EnableMouse(true)
    -- Klicks gehen weiter an die Karte
    if p.SetMouseClickEnabled then p:SetMouseClickEnabled(false) end
    p:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.Colored(Diseases[self.id]))
        GameTooltip:AddLine(self.mine and L.MAP_MINE or L.MAP_OTHER, 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return p
end

local function draw()
    local shown = Read(WorldMapFrame.GetMapID, WorldMapFrame)
    local canvas = WorldMapFrame:GetCanvas()
    local w, h, zoom, used = canvas:GetWidth(), canvas:GetHeight(), WorldMapFrame:GetCanvasScale(), 0
    if not zoom or zoom <= 0 then zoom = 1 end
    local level, fighting = pinLevel(canvas), InCombatLockdown()
    local function put(g, mine)
        local x, y = place(g, shown)
        if not x then return end
        used = used + 1
        local p = pins[used] or newPin(canvas)
        pins[used] = p
        local c, n = Diseases[g.id].color, tonumber(g.germ) or 0
        p.id, p.mine = g.id, mine
        p.tex:SetVertexColor(c[1], c[2], c[3])
        p:SetScale(1 / zoom)
        -- Ebenen auf der Karte sind im Kampf gesperrt, danach wird neu gezeichnet
        if not fighting then p:SetFrameLevel(level + (mine and 5 or 0)) end
        p:ClearAllPoints()
        -- Ein paar Pixel Versatz, damit Keime am selben Ort nicht genau übereinander liegen
        p:SetPoint("CENTER", canvas, "TOPLEFT", x * w * zoom + n % 13 - 6, -y * h * zoom + n % 11 - 5)
        p:Show()
    end
    if shown and ns.Options().mapShow then
        for _, g in pairs(germs) do put(g, false) end
        for _, a in ipairs(ns.Active()) do if a.germ and a.map then put(a, true) end end
    end
    for i = used + 1, #pins do pins[i]:Hide() end
    Map.shown = used
    button.face:SetDesaturated(not ns.Options().mapShow)
end

function Map.Refresh()
    if not button or not WorldMapFrame:IsShown() then return end
    local ok, err = pcall(draw)
    if not ok then stats.error = tostring(err) end
end

------------------------------------------------------------------ Schalter
function Map.ToggleShow()
    local o = ns.Options()
    o.mapShow = not o.mapShow
    ns.Chat(o.mapShow and L.MAP_ON or L.MAP_OFF)
    Map.Refresh()
    refreshSwitch()
end

-- Wer nicht teilt, verlässt den Kanal und sieht nur noch die eigenen Keime
function Map.ToggleShare()
    local o = ns.Options()
    if o.mapShare then
        for _, a in ipairs(ns.Active()) do if a.germ then post("H^" .. a.germ, true) end end
        o.mapShare = false
        germs, count = {}, 0
        if LeaveChannelByName then pcall(LeaveChannelByName, CHANNEL) end
    else
        o.mapShare = true
        join(1)
    end
    ns.Chat(o.mapShare and L.MAP_SHARE_ON or L.MAP_SHARE_OFF)
    Map.Refresh()
end

local function tooltip(self)
    local o = ns.Options()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L.MAP)
    GameTooltip:AddLine(L.MAP_COUNT:format(Map.shown or 0), 1, 1, 1)
    GameTooltip:AddLine(L.MAP_PRIVACY, 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.MAP_LEFT:format(o.mapShow and L.ON or L.OFF), 0.7, 0.7, 0.7)
    GameTooltip:AddLine(L.MAP_RIGHT:format(o.mapShare and L.ON or L.OFF), 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function attach()
    if button or not WorldMapFrame or not WorldMapFrame.GetCanvas then return end
    local host = WorldMapFrame.ScrollContainer or WorldMapFrame
    button = CreateFrame("Button", "AzerothSeucheMapButton", host)
    button:SetSize(30, 30)
    button:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 10, 10)
    button:SetFrameLevel(host:GetFrameLevel() + 3000)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button.face = button:CreateTexture(nil, "ARTWORK")
    button.face:SetAllPoints()
    button.face:SetTexture(MEDIA .. "icon")
    button:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then Map.ToggleShare() else Map.ToggleShow() end
        tooltip(self)
    end)
    button:SetScript("OnEnter", tooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    WorldMapFrame:HookScript("OnShow", Map.Refresh)
    if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", Map.Refresh) end
    if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", Map.Refresh) end
    joinOpenMap()
    Map.Refresh()
end

function Map.Start()
    attach()
    if not button then
        local f = CreateFrame("Frame")
        f:RegisterEvent("ADDON_LOADED")
        f:SetScript("OnEvent", function(self)
            attach()
            if button then self:UnregisterEvent("ADDON_LOADED") end
        end)
    end
    C_Timer.After(JOIN_WAIT, function() join(1) end)
end

function Map.Status()
    return L.STATUS_MAP:format(tostring(channel() or "-"), stats.sent, tostring(stats.code), stats.got, count,
        button and L.ON or L.OFF, Map.openMap and L.ON or L.OFF, stats.error or "-")
end
