-- Azeroth-Seuche: Nies-Knopf, Fundkarte und Impfpass
local _, ns = ...
local L, Diseases, Read = ns.L, ns.Diseases, ns.Read
local MEDIA = "Interface\\AddOns\\AzerothSeuche\\Media\\"
local UI = {}
ns.UI = UI

local INK, GREY = { 0.16, 0.13, 0.1 }, { 0.48, 0.44, 0.38 }
-- Dunkle Töne, damit die Seltenheit auf hellem Papier lesbar bleibt
local PAPER_RARITY = { { 0.35, 0.33, 0.3 }, { 0.05, 0.42, 0.1 }, { 0.08, 0.25, 0.65 }, { 0.72, 0.28, 0 }, { 0.42, 0.15, 0.7 } }

local function text(parent, size, color, flags)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(STANDARD_TEXT_FONT, size, flags or "")
    if color then f:SetTextColor(color[1], color[2], color[3]) end
    f:SetJustifyH("LEFT")
    return f
end

local function fill(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(r, g, b, a or 1)
    return t
end

local function icon(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return t
end

-- big: höher und mit größerer Schrift, für den Impfpass
local function paperButton(parent, width, onClick, big)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, big and 32 or 24)
    fill(b, "BACKGROUND", 0.55, 0.48, 0.38):SetAllPoints()
    local inner = fill(b, "BORDER", 0.9, 0.86, 0.76)
    inner:SetPoint("TOPLEFT", 1, -1)
    inner:SetPoint("BOTTOMRIGHT", -1, 1)
    local hover = fill(b, "HIGHLIGHT", 0.4, 0.6, 0.2, 0.25)
    hover:SetAllPoints()
    b.text = text(b, big and 14 or 12, INK)
    b.text:SetPoint("CENTER")
    b:SetScript("OnClick", function() onClick() UI.Refresh() end)
    return b
end

local function minutesLeft(a) return math.max(1, math.ceil((a.till - time()) / 60)) end

local function savePosition(frame, key)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        ns.Options()[key] = { point, relative, x, y }
    end)
    local p = ns.Options()[key]
    if p then
        frame:ClearAllPoints()
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
end

------------------------------------------------------------------ Nies-Knopf
local button
local function buttonTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(L.SNEEZE, 1, 0.82, 0)
    local target = ns.UnitFull("target")
    if button.match:IsShown() and target then GameTooltip:AddLine(L.HAS_ADDON:format(target), 0.4, 1, 0.3) end
    local selected = ns.Selected()
    if not selected then GameTooltip:AddLine(L.BTN_HEALTHY, 1, 1, 1) end
    for _, a in ipairs(ns.Active()) do
        GameTooltip:AddDoubleLine((a == selected and "> " or "") .. ns.Colored(Diseases[a.id]), L.MINUTES:format(minutesLeft(a)), 1, 1, 1, 0.8, 0.8, 0.8)
    end
    GameTooltip:AddLine(" ")
    for _, k in ipairs({ "BTN_LEFT", "BTN_RIGHT", "BTN_SHIFT", "BTN_DRAG" }) do GameTooltip:AddLine(L[k], 0.7, 0.7, 0.7) end
    GameTooltip:Show()
end

local function createButton()
    button = CreateFrame("Button", "AzerothSeucheButton", UIParent)
    button:SetSize(46, 46)
    button:SetPoint("CENTER", 260, -120)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    savePosition(button, "buttonPos")
    button.border = fill(button, "BACKGROUND", 0.1, 0.1, 0.1)
    button.border:SetAllPoints()
    button.icon = icon(button, 40)
    button.icon:SetPoint("CENTER")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.label = text(button, 12, { 1, 1, 1 }, "OUTLINE")
    button.label:SetPoint("TOP", button, "BOTTOM", 0, -2)
    button.time = text(button, 13, { 1, 1, 1 }, "OUTLINE")
    button.time:SetPoint("BOTTOMRIGHT", -3, 4)
    -- Leuchtet auf, wenn das Ziel das Addon auch hat
    button.match = button:CreateTexture(nil, "OVERLAY", nil, 7)
    button.match:SetSize(20, 20)
    button.match:SetPoint("CENTER", button, "TOPRIGHT", -2, -2)
    button.match:SetTexture(MEDIA .. "icon")
    button.match:Hide()
    button:SetScript("OnClick", function(self, mouse)
        if IsShiftKeyDown() then UI.Toggle()
        elseif mouse == "RightButton" then ns.CycleSelected() buttonTooltip(self)
        else ns.Net.Sneeze() end
    end)
    button:SetScript("OnEnter", buttonTooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI.UpdateButton()
    if not button then return end
    button:SetShown(ns.Options().button)
    button.match:SetShown(Read(UnitIsPlayer, "target") == true and ns.Net.HasAddon(ns.UnitFull("target")))
    local a = ns.Selected()
    local c = a and ns.RARITY_COLORS[Diseases[a.id].rarity] or { 0.3, 0.3, 0.3 }
    button.border:SetColorTexture(c[1], c[2], c[3])
    button.icon:SetTexture(a and Diseases[a.id].icon or MEDIA .. "icon")
    button.icon:SetDesaturated(not a)
    button.label:SetText(L.SNEEZE)
    button.time:SetText(a and minutesLeft(a) or "")
end

------------------------------------------------------------------ Knopf an der Minikarte
local mini
function UI.UpdateMinimap()
    if not mini then return end
    local o = ns.Options()
    local angle, radius = math.rad(o.minimapAngle), Minimap:GetWidth() / 2 + 6
    mini:ClearAllPoints()
    mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    mini:SetShown(o.minimap)
end

-- Beim Ziehen folgt der Knopf dem Mauszeiger rund um die Karte
local function dragMini()
    local x, y = GetCursorPosition()
    local scale, mx, my = Minimap:GetEffectiveScale(), Minimap:GetCenter()
    ns.Options().minimapAngle = math.deg((math.atan2 or math.atan)(y / scale - my, x / scale - mx))
    UI.UpdateMinimap()
end

local function miniTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(L.TITLE, 1, 0.82, 0)
    if #ns.Active() == 0 then GameTooltip:AddLine(L.BTN_HEALTHY, 1, 1, 1) end
    for _, a in ipairs(ns.Active()) do
        GameTooltip:AddDoubleLine(ns.Colored(Diseases[a.id]), L.MINUTES:format(minutesLeft(a)), 1, 1, 1, 0.8, 0.8, 0.8)
    end
    local task = ns.Lab.Current()
    if task then
        GameTooltip:AddDoubleLine(L.LAB_TASKS[task.key][1], #task.names .. " / " .. ns.Lab.Tasks[task.key].goal, 1, 1, 1, 0.8, 0.8, 0.8)
    end
    GameTooltip:AddLine(" ")
    for _, line in ipairs(L.MINI) do GameTooltip:AddLine(line, 0.7, 0.7, 0.7) end
    GameTooltip:Show()
end

local function createMini()
    if not Minimap then return end
    mini = CreateFrame("Button", "AzerothSeucheMinimapButton", Minimap)
    mini:SetSize(32, 32)
    mini:SetFrameStrata("MEDIUM")
    mini:SetFrameLevel(8)
    mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    mini:RegisterForDrag("LeftButton")
    local face = mini:CreateTexture(nil, "ARTWORK")
    face:SetSize(21, 21)
    face:SetPoint("CENTER", 0, 1)
    face:SetTexture(MEDIA .. "icon")
    face:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    local ring = mini:CreateTexture(nil, "OVERLAY")
    ring:SetSize(54, 54)
    ring:SetPoint("TOPLEFT")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    mini:SetScript("OnClick", function(_, mouse)
        GameTooltip:Hide()
        if mouse == "RightButton" then
            if IsShiftKeyDown() then UI.OpenNews() else UI.ToggleLab() end
        elseif IsShiftKeyDown() then ns.Doctor.Visit()
        else UI.Toggle() end
    end)
    mini:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", dragMini)
    end)
    mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    mini:SetScript("OnEnter", miniTooltip)
    mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
    UI.UpdateMinimap()
end

------------------------------------------------------------------ Fundkarte
local card, legend
local waiting = {}
local function nextCard()
    local c = table.remove(waiting, 1)
    if not c then card:Hide() return end
    local col = c.color
    card.border:SetColorTexture(col[1], col[2], col[3])
    card.title:SetText(c.title)
    card.title:SetTextColor(col[1], col[2], col[3])
    card.icon:SetTexture(c.icon)
    card.name:SetText(c.name)
    card.info:SetText(c.info)
    card.age = 0
    card:SetAlpha(0)
    card:Show()
end

local function createCard()
    card = CreateFrame("Frame", nil, UIParent)
    card:SetSize(380, 104)
    card:SetPoint("TOP", 0, -150)
    card:SetFrameStrata("HIGH")
    card:EnableMouse(false)
    card.border = fill(card, "BACKGROUND", 1, 1, 1)
    card.border:SetAllPoints()
    local back = fill(card, "BORDER", 0.07, 0.09, 0.06, 1)
    back:SetPoint("TOPLEFT", 2, -2)
    back:SetPoint("BOTTOMRIGHT", -2, 2)
    card.icon = icon(card, 72)
    card.icon:SetPoint("LEFT", 16, 0)
    card.title = text(card, 14)
    card.title:SetPoint("TOPLEFT", 104, -14)
    card.name = text(card, 20, { 1, 1, 1 })
    card.name:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -5)
    card.name:SetWidth(264)
    card.name:SetWordWrap(false)
    card.info = text(card, 12, { 0.8, 0.8, 0.8 })
    card.info:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -5)
    card.info:SetWidth(264)
    card:Hide()
    card:SetScript("OnUpdate", function(self, dt)
        self.age = self.age + dt
        self:SetAlpha(math.max(0, math.min(1, self.age * 4, (5.5 - self.age) * 2)))
        if self.age >= 5.5 then nextCard() end
    end)
end

function UI.Notice(icon, title, name, info, color)
    if not card then return end
    waiting[#waiting + 1] = { icon = icon, title = title, name = name, info = info, color = color }
    if not card:IsShown() and not legend:IsShown() then nextCard() end
end

-- Großer Auftritt einer legendären Streamer-Seuche, nur außerhalb des Kampfes
local LEGEND_TIME = 7
local function endLegend()
    legend:Hide()
    if #waiting > 0 and not card:IsShown() then nextCard() end
end

local function createLegend()
    legend = CreateFrame("Frame", nil, UIParent)
    legend:SetSize(560, 330)
    legend:SetPoint("TOP", 0, -90)
    legend:SetFrameStrata("HIGH")
    legend:EnableMouse(false)
    legend.rays = legend:CreateTexture(nil, "BACKGROUND")
    legend.rays:SetSize(420, 420)
    legend.rays:SetPoint("CENTER", legend, "TOP", 0, -110)
    legend.rays:SetTexture(MEDIA .. "rays")
    legend.icon = icon(legend, 140)
    legend.icon:SetPoint("CENTER", legend, "TOP", 0, -110)
    legend.globe = legend:CreateTexture(nil, "ARTWORK")
    legend.globe:SetPoint("CENTER", legend, "TOP", 0, -104)
    legend.globe:SetTexture(MEDIA .. "globe")
    local banner = CreateFrame("Frame", nil, legend)
    banner:SetSize(560, 118)
    banner:SetPoint("BOTTOM")
    legend.border = fill(banner, "BACKGROUND", 1, 1, 1)
    legend.border:SetAllPoints()
    local back = fill(banner, "BORDER", 0.07, 0.09, 0.06, 1)
    back:SetPoint("TOPLEFT", 3, -3)
    back:SetPoint("BOTTOMRIGHT", -3, 3)
    legend.title = text(banner, 16)
    legend.title:SetPoint("TOP", 0, -14)
    legend.name = text(banner, 30, { 1, 1, 1 })
    legend.name:SetPoint("TOP", 0, -38)
    legend.name:SetWidth(530)
    legend.name:SetWordWrap(false)
    legend.info = text(banner, 14, { 0.85, 0.85, 0.85 })
    legend.info:SetPoint("TOP", 0, -84)
    for _, k in ipairs({ "title", "name", "info" }) do legend[k]:SetJustifyH("CENTER") end
    legend:Hide()
    legend:SetScript("OnUpdate", function(self, dt)
        self.age = self.age + dt
        if self.age >= LEGEND_TIME or InCombatLockdown() then return endLegend() end
        self:SetAlpha(math.max(0, math.min(1, self.age * 2.5, LEGEND_TIME - self.age)))
        local grow = 1 - (1 - math.min(1, self.age / 0.7)) ^ 3
        self.icon:SetSize(40 + 100 * grow, 40 + 100 * grow)
        self.globe:SetSize(70 + 140 * grow, 70 + 140 * grow)
        self.globe:SetRotation(math.sin(self.age * 2.2) * 0.09)
        self.rays:SetRotation(self.age * 0.15)
    end)
end

local function bigShow(d, title, info, c, rays, sound, globe)
    if not legend then return end
    legend.border:SetColorTexture(c[1], c[2], c[3])
    legend.title:SetText(title)
    legend.title:SetTextColor(c[1], c[2], c[3])
    legend.rays:SetVertexColor(rays[1], rays[2], rays[3], 0.6)
    legend.icon:SetTexture(d.icon)
    legend.icon:SetShown(not globe)
    legend.globe:SetShown(globe == true)
    legend.name:SetText(d.name)
    legend.info:SetText(info)
    legend.age = 0
    legend:SetAlpha(0)
    legend:Show()
    ns.Effects.Sound(sound)
end

local function showAllowed() return ns.Options().effects > 0 and not InCombatLockdown() end

function UI.Legend(d, from) bigShow(d, L.LEGEND, from, ns.RARITY_COLORS[4], d.color, "fanfare") end

local ALARM_COLOR = { 0.95, 0.2, 0.15 }
function UI.Pandemic(d, info)
    if showAllowed() then
        bigShow(d, L.PANDEMIC, info, ALARM_COLOR, ALARM_COLOR, "alarm", true)
        return ns.Effects.Alarm(LEGEND_TIME)
    end
    UI.Notice(d.icon, L.PANDEMIC, d.name, info, ALARM_COLOR)
end

function UI.PandemicDemo()
    if InCombatLockdown() then return ns.Chat(L.PREVIEW_COMBAT) end
    ns.Chat(L.PANDEMIC_DEMO)
    UI.Pandemic(Diseases[1], L.PANDEMIC_LINK:format(250))
end

function UI.Card(d, title, from, id, link)
    local stage = ns.Spread(link or 1)
    if stage == ns.PANDEMIC and ns.Alarm(id) then return UI.Pandemic(d, L.PANDEMIC_LINK:format(link)) end
    if d.legend and showAllowed() then return UI.Legend(d, from) end
    UI.Notice(d.icon, title, d.name, ns.RarityText(d) .. (stage > 1 and " - " .. L.SPREAD[stage] or "") .. "\n" .. from, ns.RARITY_COLORS[d.rarity])
end

------------------------------------------------------------------ Ärztliche Anordnung
local sheet
local function createSheet()
    sheet = CreateFrame("Frame", "AzerothSeucheOrder", UIParent)
    sheet:SetSize(300, 132)
    sheet:SetPoint("LEFT", 40, 80)
    sheet:SetFrameStrata("MEDIUM")
    sheet:EnableMouse(true)
    savePosition(sheet, "orderPos")
    fill(sheet, "BACKGROUND", 0.3, 0.19, 0.1):SetAllPoints()
    local paper = fill(sheet, "BORDER", 0.95, 0.92, 0.84)
    paper:SetPoint("TOPLEFT", 3, -3)
    paper:SetPoint("BOTTOMRIGHT", -3, 3)
    sheet.icon = icon(sheet, 32)
    sheet.icon:SetPoint("TOPLEFT", 12, -12)
    sheet.title = text(sheet, 14, INK)
    sheet.title:SetPoint("TOPLEFT", 52, -12)
    sheet.doctor = text(sheet, 11, GREY)
    sheet.doctor:SetPoint("TOPLEFT", 52, -30)
    sheet.text = text(sheet, 13, INK)
    sheet.text:SetPoint("TOPLEFT", 12, -52)
    sheet.text:SetWidth(276)
    sheet.reward = text(sheet, 11, GREY)
    sheet.reward:SetPoint("TOPLEFT", sheet.text, "BOTTOMLEFT", 0, -6)
    sheet.reward:SetWidth(276)
    sheet.yes = paperButton(sheet, 132, ns.Doctor.Accept)
    sheet.yes:SetPoint("BOTTOMLEFT", 12, 12)
    sheet.yes.text:SetText(L.ACCEPT)
    sheet.no = paperButton(sheet, 132, ns.Doctor.Decline)
    sheet.no:SetPoint("BOTTOMRIGHT", -12, 12)
    sheet.no.text:SetText(L.DECLINE)
    sheet.back = fill(sheet, "ARTWORK", 0.8, 0.75, 0.65)
    sheet.back:SetPoint("BOTTOMLEFT", 12, 12)
    sheet.back:SetSize(276, 18)
    sheet.bar = sheet:CreateTexture(nil, "ARTWORK", nil, 1)
    sheet.bar:SetPoint("BOTTOMLEFT", 12, 12)
    sheet.bar:SetHeight(18)
    sheet.count = text(sheet, 12, INK)
    sheet.count:SetPoint("CENTER", sheet.back)
    sheet:Hide()
end

local function clockText(s) return ("%d:%02d"):format(math.floor(s / 60), math.floor(s % 60)) end

function UI.UpdateOrder()
    if not sheet then return end
    local offer, order = ns.Doctor.Pending(), ns.Doctor.Current()
    local o = offer or order
    sheet:SetShown(o ~= nil)
    if not o then return end
    sheet:SetHeight(offer and 170 or 132)
    sheet.icon:SetTexture(Diseases[o.id].icon)
    sheet.title:SetText(L.DOC_OFFER)
    sheet.doctor:SetText(L.DOCTOR .. ", " .. Diseases[o.id].name)
    sheet.text:SetText(ns.Doctor.Text(o.kind))
    sheet.reward:SetText(offer and (L.SCOLD[o.kind] and L.DOC_REWARD or L.DOC_REWARD_SAFE) or order.strikes > 0 and L.DOC_WARNED or "")
    for _, k in ipairs({ "yes", "no" }) do sheet[k]:SetShown(offer ~= nil) end
    for _, k in ipairs({ "back", "bar", "count" }) do sheet[k]:SetShown(offer == nil) end
    if offer then return end
    local rule = ns.Doctor.Orders[o.kind]
    local paused = ns.Doctor.Paused()
    sheet.bar:SetWidth(math.max(1, 276 * math.min(1, o.done / rule.goal)))
    if paused then sheet.bar:SetColorTexture(0.6, 0.6, 0.6)
    elseif o.strikes > 0 then sheet.bar:SetColorTexture(0.95, 0.6, 0.2)
    else sheet.bar:SetColorTexture(0.5, 0.75, 0.3) end
    sheet.count:SetText(paused and L.DOC_PAUSED
        or rule.count and o.done .. " / " .. rule.goal
        or clockText(o.done) .. " / " .. clockText(rule.goal))
end

------------------------------------------------------------------ Krankenakte
local book
local chosen = 1
local rows, normal = {}, {}
for id in ipairs(Diseases) do normal[id] = id end
local LISTS = { normal, ns.Kalimdor, ns.East, ns.Races, ns.Streamer.ids }
local ROWS = 10
local tab, first = 1, 0         -- offene Seite und wie viele Zeilen davor liegen
-- Auf der Streamer-Seite bleibt die letzte Zeile für den Knopf "Eigene Seuche?" frei
local function perPage(t) return LISTS[t] == ns.Streamer.ids and ROWS - 1 or ROWS end

local function count(ids)
    local n = 0
    for _, id in ipairs(ids) do if ns.Record(id) then n = n + 1 end end
    return n, #ids
end

-- Schlägt die Seite auf, auf der eine Krankheit steht
local function open(id)
    chosen = id
    for t, ids in ipairs(LISTS) do
        for i, other in ipairs(ids) do
            if other == id then tab, first = t, math.floor((i - 1) / perPage(t)) * perPage(t) end
        end
    end
end

local function turn(by)
    local to = first + by * perPage(tab)
    if to < 0 or to >= #LISTS[tab] then return end
    first = to
end

local function hintOf(d)
    if d.map then return L.ZONE_HINT:format(ns.ZoneName(d.map)) end
    if d.race then return L.RACE_HINT:format(d.race) end
    return d.hint
end

local function createRow(i)
    local r = CreateFrame("Button", nil, book)
    r:SetSize(356, 42)
    r:SetPoint("TOPLEFT", 26, -154 - (i - 1) * 44)
    r.mark = fill(r, "BACKGROUND", 0.4, 0.6, 0.2, 0.3)
    r.mark:SetAllPoints()
    fill(r, "HIGHLIGHT", 0.4, 0.6, 0.2, 0.15):SetAllPoints()
    r.icon = icon(r, 34)
    r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 16)
    r.name:SetPoint("LEFT", 50, 0)
    r.name:SetWidth(240)
    r.name:SetWordWrap(false)
    r.state = text(r, 14, { 0.1, 0.42, 0.1 })
    r.state:SetPoint("RIGHT", -10, 0)
    r:SetScript("OnClick", function() chosen = LISTS[tab][first + i] or chosen UI.Refresh() end)
    rows[i] = r
end

-- Fenster mit dem Link zum Baukasten. Addons können keine Webseiten öffnen, nur Text zum Kopieren zeigen.
local KIT = "https://claude.ai/artifact/7unvkBMpc9LzN1rfw8s9Wv"
local link
local function showLink()
    if not link then
        link = CreateFrame("Frame", "AzerothSeucheLink", UIParent)
        link:SetSize(560, 196)
        link:SetPoint("CENTER", 0, 60)
        link:SetFrameStrata("DIALOG")
        link:SetToplevel(true)
        link:EnableMouse(true)
        tinsert(UISpecialFrames, "AzerothSeucheLink")
        fill(link, "BACKGROUND", 0.3, 0.19, 0.1):SetAllPoints()
        local paper = fill(link, "BORDER", 0.95, 0.92, 0.84)
        paper:SetPoint("TOPLEFT", 6, -6)
        paper:SetPoint("BOTTOMRIGHT", -6, 6)
        local title = text(link, 20, INK)
        title:SetPoint("TOPLEFT", 24, -22)
        title:SetText(L.OWN)
        local info = text(link, 14, INK)
        info:SetPoint("TOPLEFT", 24, -54)
        info:SetWidth(512)
        info:SetSpacing(3)
        info:SetText(L.OWN_TEXT)
        local box = CreateFrame("EditBox", nil, link)
        box:SetSize(500, 30)
        box:SetPoint("BOTTOMLEFT", 30, 24)
        local frame = fill(box, "BACKGROUND", 0.55, 0.48, 0.38)
        frame:SetPoint("TOPLEFT", -6, 1)
        frame:SetPoint("BOTTOMRIGHT", 6, -1)
        local inner = fill(box, "BORDER", 1, 0.99, 0.95)
        inner:SetPoint("TOPLEFT", -5, 0)
        inner:SetPoint("BOTTOMRIGHT", 5, 0)
        box:SetFont(STANDARD_TEXT_FONT, 14, "")
        box:SetTextColor(INK[1], INK[2], INK[3])
        box:SetAutoFocus(false)
        -- Der Link bleibt stehen, auch wenn jemand hineintippt
        box:SetScript("OnTextChanged", function(self, typed)
            if typed then
                self:SetText(KIT)
                self:HighlightText()
            end
        end)
        box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        box:SetScript("OnEscapePressed", function() link:Hide() end)
        link.box = box
        local close = CreateFrame("Button", nil, link, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
        close:SetScript("OnClick", function() link:Hide() end)
    end
    link:Show()
    link.box:SetText(KIT)
    link.box:SetFocus()
    link.box:HighlightText()
end

------------------------------------------------------------------ Forschung
local lab
local LAB_BAR = 292
local function createLab()
    lab = CreateFrame("Frame", "AzerothSeucheLab", UIParent)
    lab:SetSize(324, 160)
    lab:SetPoint("CENTER", 0, 60)
    lab:SetFrameStrata("HIGH")
    lab:SetToplevel(true)
    lab:EnableMouse(true)
    savePosition(lab, "labPos")
    fill(lab, "BACKGROUND", 0.3, 0.19, 0.1):SetAllPoints()
    local paper = fill(lab, "BORDER", 0.95, 0.92, 0.84)
    paper:SetPoint("TOPLEFT", 4, -4)
    paper:SetPoint("BOTTOMRIGHT", -4, 4)
    local title = text(lab, 15, INK)
    title:SetPoint("TOPLEFT", 16, -13)
    title:SetText(L.LAB)
    lab.rank = text(lab, 12, GREY)
    lab.rank:SetPoint("TOPLEFT", 16, -32)
    lab.task = text(lab, 14, INK)
    lab.task:SetPoint("TOPLEFT", 16, -52)
    lab.text = text(lab, 13, INK)
    lab.text:SetPoint("TOPLEFT", 16, -70)
    lab.text:SetWidth(LAB_BAR)
    lab.text:SetSpacing(1)
    local back = fill(lab, "ARTWORK", 0.8, 0.74, 0.64)
    back:SetPoint("TOPLEFT", 16, -104)
    back:SetSize(LAB_BAR, 14)
    lab.bar = fill(lab, "OVERLAY", 0.5, 0.75, 0.3)
    lab.bar:SetPoint("TOPLEFT", 16, -104)
    lab.bar:SetHeight(14)
    lab.count = text(lab, 12, INK)
    lab.count:SetPoint("TOP", lab, "TOPLEFT", 16 + LAB_BAR / 2, -105)
    lab.names = text(lab, 12, GREY)
    lab.names:SetPoint("TOPLEFT", 16, -129)
    lab.names:SetWidth(LAB_BAR - 118)
    lab.names:SetWordWrap(false)
    lab.swap = paperButton(lab, 110, ns.Lab.Swap)
    lab.swap:SetPoint("BOTTOMRIGHT", -16, 12)
    lab.swap.text:SetText(L.LAB_SWAP)
    local close = CreateFrame("Button", nil, lab, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() UI.ToggleLab() end)
    lab:SetShown(ns.Options().lab == true)
end

local function refreshLab()
    local task = ns.Lab.Current()
    if not lab or not task then return end
    local goal, have = ns.Lab.Tasks[task.key].goal, #task.names
    if book then book.lab.text:SetText(L.LAB_BUTTON:format(have, goal)) end
    if not lab:IsShown() then return end
    local rank, nextAt = ns.Lab.Rank()
    lab.rank:SetText(nextAt and L.LAB_RANK:format(rank, ns.Lab.Done(), nextAt) or L.LAB_RANK_MAX:format(rank, ns.Lab.Done()))
    lab.task:SetText(L.LAB_TASKS[task.key][1])
    lab.text:SetText(L.LAB_TASKS[task.key][2])
    lab.bar:SetWidth(math.max(1, LAB_BAR * have / goal))
    lab.count:SetText(have .. " / " .. goal)
    lab.names:SetText(have > 0 and table.concat(task.names, ", ") or (task.key == "SICK" or task.key == "STAMP") and "" or L.LAB_HOW)
end

-- Das Fenster darf beim Spielen offen bleiben, darum schließt Escape es nicht
function UI.ToggleLab()
    if not lab then return end
    lab:SetShown(not lab:IsShown())
    ns.Options().lab = lab:IsShown()
    refreshLab()
end

local BOOK_W, BOOK_H = 860, 726

local function createBook()
    book = CreateFrame("Frame", "AzerothSeucheBook", UIParent)
    book:SetSize(BOOK_W, BOOK_H)
    -- Bei großer Oberflächen-Skalierung ist weniger Platz, dann schrumpft der Pass mit
    book:SetScale(math.min(1, (UIParent:GetHeight() - 20) / BOOK_H, (UIParent:GetWidth() - 20) / BOOK_W))
    book:SetPoint("CENTER")
    book:SetFrameStrata("HIGH")
    book:SetToplevel(true)
    book:EnableMouse(true)
    savePosition(book, "bookPos")
    tinsert(UISpecialFrames, "AzerothSeucheBook")
    fill(book, "BACKGROUND", 0.3, 0.19, 0.1):SetAllPoints()
    local paper = fill(book, "BORDER", 0.95, 0.92, 0.84)
    paper:SetPoint("TOPLEFT", 10, -10)
    paper:SetPoint("BOTTOMRIGHT", -10, 10)

    local cross = book:CreateTexture(nil, "ARTWORK")
    cross:SetSize(62, 62)
    cross:SetPoint("TOPLEFT", 26, -24)
    cross:SetTexture(MEDIA .. "icon")
    local title = text(book, 30, INK)
    title:SetPoint("TOPLEFT", 104, -22)
    title:SetText(L.RECORD)
    book.patient = text(book, 14, GREY)
    book.patient:SetPoint("TOPLEFT", 104, -56)
    book.progress = text(book, 18, INK)
    book.progress:SetPoint("TOPRIGHT", -60, -28)
    book.lab = paperButton(book, 200, function() UI.ToggleLab() end, true)
    book.lab:SetPoint("TOPRIGHT", -26, -60)
    book.motto = text(book, 14, GREY)
    book.motto:SetPoint("TOPLEFT", 104, -75)
    local close = CreateFrame("Button", nil, book, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -8, -8)
    close:SetScript("OnClick", function() book:Hide() end)

    local line = fill(book, "ARTWORK", 0.7, 0.62, 0.5)
    line:SetPoint("TOPLEFT", 26, -100)
    line:SetPoint("TOPRIGHT", -26, -100)
    line:SetHeight(1)
    local split = fill(book, "ARTWORK", 0.7, 0.62, 0.5)
    split:SetPoint("TOPLEFT", 402, -154)
    split:SetPoint("BOTTOMLEFT", 402, 88)
    split:SetWidth(1)
    for i = 1, ROWS do createRow(i) end
    book.tabs = {}
    for t, ids in ipairs(LISTS) do
        local b = paperButton(book, 152, function()
            open(ids[1])
            for i = #ids, 1, -1 do if ns.Record(ids[i]) then chosen = ids[i] end end
            first = 0
        end, true)
        b:SetPoint("TOPLEFT", 26 + (t - 1) * 164, -110)
        b.mark = fill(b, "ARTWORK", 0.4, 0.6, 0.2, 0.35)
        b.mark:SetAllPoints()
        book.tabs[t] = b
    end
    book.back = paperButton(book, 48, function() turn(-1) end, true)
    book.back:SetPoint("TOPLEFT", 26, -604)
    book.back.text:SetText("<")
    book.next = paperButton(book, 48, function() turn(1) end, true)
    book.next:SetPoint("TOPLEFT", 334, -604)
    book.next.text:SetText(">")
    book.pager = text(book, 14, GREY)
    book.pager:SetPoint("TOP", book, "TOPLEFT", 204, -613)
    book:EnableMouseWheel(true)
    book:SetScript("OnMouseWheel", function(_, delta) turn(-delta) UI.Refresh() end)
    book.outbreak = paperButton(book, 240, function() ns.Streamer.Outbreak(chosen) end, true)
    -- unter der Liste, bei mehreren Seiten zwischen den Blätter-Knöpfen
    book.outbreak:SetPoint("TOPLEFT", 84, -604)
    book.outbreak.text:SetText(L.OUTBREAK)
    book.own = paperButton(book, 240, showLink, true)
    book.own:SetPoint("TOPLEFT", 84, -560)
    book.own.text:SetText(L.OWN)

    book.icon = icon(book, 88)
    book.icon:SetPoint("TOPLEFT", 424, -156)
    book.name = text(book, 24, INK)
    book.name:SetPoint("TOPLEFT", 528, -156)
    book.name:SetWidth(306)
    book.rarity = text(book, 16)
    book.rarity:SetPoint("TOPLEFT", book.name, "BOTTOMLEFT", 0, -4)
    book.spread = text(book, 16)
    book.spread:SetPoint("TOPLEFT", book.rarity, "BOTTOMLEFT", 0, -3)
    book.text = text(book, 15, INK)
    book.text:SetPoint("TOPLEFT", 424, -258)
    book.text:SetWidth(410)
    book.symptoms = text(book, 15, INK)
    book.symptoms:SetPoint("TOPLEFT", book.text, "BOTTOMLEFT", 0, -16)
    book.symptoms:SetWidth(410)
    book.symptoms:SetSpacing(5)
    book.facts = text(book, 15, INK)
    book.facts:SetPoint("TOPLEFT", book.symptoms, "BOTTOMLEFT", 0, -16)
    book.facts:SetWidth(410)
    book.facts:SetSpacing(5)
    book.preview = paperButton(book, 170, function()
        if not ns.Record(chosen) then return end
        if InCombatLockdown() then return ns.Chat(L.PREVIEW_COMBAT) end
        ns.Effects.Preview(chosen)
    end, true)
    book.preview:SetPoint("BOTTOMLEFT", 424, 90)

    local o = ns.Options()
    book.attacks = paperButton(book, 230, function() o.attacks = (o.attacks + 1) % 3 end, true)
    book.attacks:SetPoint("LEFT", book.preview, "RIGHT", 10, 0)
    book.effects = paperButton(book, 172, function() o.effects = (o.effects + 1) % 3 ns.Effects.Update() end, true)
    book.effects:SetPoint("BOTTOMLEFT", 26, 28)
    book.sound = paperButton(book, 118, function() o.sound = not o.sound end, true)
    book.sound:SetPoint("LEFT", book.effects, "RIGHT", 10, 0)
    book.infectable = paperButton(book, 172, function() o.infectable = not o.infectable end, true)
    book.infectable:SetPoint("LEFT", book.sound, "RIGHT", 10, 0)
    book.camera = paperButton(book, 158, function()
        o.camera = not o.camera
        if o.camera then ns.Chat(L.CAMERA_ON) else ns.Senses.Stop() end
        ns.Effects.Update()
    end, true)
    book.camera:SetPoint("LEFT", book.infectable, "RIGHT", 10, 0)
    book.doctor = paperButton(book, 148, ns.Doctor.Visit, true)
    book.doctor:SetPoint("LEFT", book.camera, "RIGHT", 10, 0)
    book.doctor.text:SetText(L.VISIT)
    book.stamp = book:CreateTexture(nil, "OVERLAY")
    book.stamp:SetSize(108, 108)
    book.stamp:SetPoint("BOTTOMRIGHT", -28, 140)
    book.stamp:SetTexture(MEDIA .. "stamp")
    book.pandemic = book:CreateTexture(nil, "OVERLAY")
    book.pandemic:SetSize(108, 108)
    book.pandemic:SetPoint("BOTTOMRIGHT", -28, 258)
    book.pandemic:SetTexture(MEDIA .. "pandemic")
    book:Hide()
end

-- Auf Papier lesbar: Einzelfall, Ausbruch, Epidemie, Pandemie
local SPREAD_COLORS = { GREY, { 0.5, 0.38, 0 }, { 0.72, 0.32, 0 }, { 0.7, 0.08, 0.05 } }

function UI.Refresh()
    UI.UpdateButton()
    refreshLab()
    if not book or not book:IsShown() then return end
    local active = {}
    for _, a in ipairs(ns.Active()) do active[a.id] = a end
    book.patient:SetText(L.PATIENT:format(ns.UnitFull("player") or "?", ns.Given(), ns.DB().stamps or 0))
    local n, all = 0, 0
    for t, ids in ipairs(LISTS) do
        local have, max = count(ids)
        -- Streamer-Seuchen zählen nicht zur Gesamtzahl
        if ids ~= ns.Streamer.ids then n, all = n + have, all + max end
        book.tabs[t].text:SetText(L.TABS[t]:format(have, max))
        book.tabs[t].mark:SetShown(t == tab)
    end
    local honor = ns.Streamer.BestHonor()
    book.motto:SetText(honor and L.HONOR .. ": " .. honor or L.MOTTO)
    book.motto:SetTextColor(unpack(honor and PAPER_RARITY[4] or GREY))
    book.progress:SetText(L.TOTAL:format(n, all))
    local pages = math.ceil(#LISTS[tab] / perPage(tab))
    book.pager:SetText(L.PAGER:format(first / perPage(tab) + 1, pages))
    book.back:SetShown(pages > 1)
    book.next:SetShown(pages > 1)
    book.pager:SetShown(pages > 1 and not ns.Streamer.IsMine(chosen))
    book.outbreak:SetShown(ns.Streamer.IsMine(chosen))
    local ids = LISTS[tab]
    book.own:SetShown(ids == ns.Streamer.ids)
    for i, r in ipairs(rows) do
        local id = i <= perPage(tab) and ids[first + i] or nil
        r:SetShown(id ~= nil)
        -- Leere Zeilen auf der Streamer-Seite zeigen nichts, brauchen aber gültige Werte
        id = id or 1
        local d, known = Diseases[id], ns.Record(id)
        local c = known and PAPER_RARITY[d.rarity] or GREY
        r.icon:SetTexture(d.icon)
        r.icon:SetDesaturated(not known)
        r.icon:SetAlpha(known and 1 or 0.35)
        r.name:SetText(known and d.name or d.map and "? " .. ns.ZoneName(d.map) or d.race and "? " .. d.race or "???")
        r.name:SetTextColor(c[1], c[2], c[3])
        r.state:SetText(active[id] and L.ACTIVE or known and known.n .. "x" or "")
        r.mark:SetShown(id == chosen)
    end

    local d, r = Diseases[chosen], ns.Record(chosen)
    local c = PAPER_RARITY[d.rarity]
    book.icon:SetTexture(d.icon)
    book.icon:SetDesaturated(not r)
    book.icon:SetAlpha(r and 1 or 0.35)
    book.name:SetText(r and d.name or "???")
    book.rarity:SetText(ns.RarityText(d))
    book.rarity:SetTextColor(c[1], c[2], c[3])
    book.preview.text:SetText(r and L.PREVIEW or L.PREVIEW_LOCKED)
    local far = r and (r.far or r.link) or 1
    local stage = ns.Spread(far)
    book.spread:SetText(r and L.SPREAD_LINE:format(L.SPREAD[stage], far) or "")
    book.spread:SetTextColor(unpack(SPREAD_COLORS[stage]))
    book.pandemic:SetShown(stage == ns.PANDEMIC)
    book.stamp:SetShown(r ~= nil and (r.stamps or 0) > 0)
    book.preview:SetAlpha(r and 1 or 0.5)
    if r then
        local honor = ns.Streamer.Honor(chosen)
        book.text:SetText(d.text)
        book.symptoms:SetText(L.SYMPTOMS .. ":\n- " .. table.concat(d.symptoms, "\n- "))
        local from = r.kind == "starter" and L.CAUGHT_STARTER or r.kind == "mutation" and L.CAUGHT_MUTATION or r.kind == "patient" and L.PATIENT_ZERO or r.kind == "pet" and L.CAUGHT_PET:format(r.who or L.PET) or r.who or L.NPC
        book.facts:SetText(table.concat({
            L.FIRST .. ": " .. date(L.DATE, r.first),
            L.WHERE .. ": " .. (r.zone or "?"),
            L.BY .. ": " .. from,
            -- Wer einen Titel hat, ist immer Glied 2 der Kette
            honor and L.HONOR .. ": " .. honor or L.CHAIN .. ": " .. r.link,
            L.TIMES .. ": " .. r.n .. "x",
            L.GIVEN .. ": " .. r.given .. "x",
            L.STAMPS .. ": " .. (r.stamps or 0),
            r.healer and L.HEALED_LABEL .. ": " .. r.healer or nil,
        }, "\n"))
    else
        book.text:SetText(L.UNKNOWN)
        book.symptoms:SetText(L.HINT .. hintOf(d))
        book.facts:SetText("")
    end

    local o = ns.Options()
    book.effects.text:SetText(L.EFFECTS:format(L.LEVELS[o.effects]))
    book.attacks.text:SetText(L.ATTACKS:format(L.ATTACK_MODES[o.attacks]))
    book.camera.text:SetText(L.CAMERA:format(o.camera and L.ON or L.OFF))
    book.sound.text:SetText(L.SOUND:format(o.sound and L.ON or L.OFF))
    book.infectable.text:SetText(L.INFECTABLE:format(o.infectable and L.ON or L.OFF))
end

function UI.Toggle()
    if not book then return end
    book:SetShown(not book:IsShown())
    -- Mit der aktuellen Krankheit öffnen, sonst mit der ersten bekannten
    local a = ns.Selected()
    local id = a and a.id or ns.Record(chosen) and chosen
    for _, ids in ipairs(LISTS) do
        for _, other in ipairs(ids) do
            if not id and ns.Record(other) then id = other end
        end
    end
    open(id or 1)
    UI.Refresh()
end

------------------------------------------------------------------ Der gelbe Schein: Neuigkeiten nach einem Update
local note
local NOTE_W, NOTE_H, FORM = 800, 562, { 0.55, 0.42, 0.05 }

-- Ein Feld wie auf einem Formular: dünner Rahmen, kleine Beschriftung, darunter der Eintrag
local function field(x, y, w, h, label)
    local edge = fill(note, "ARTWORK", FORM[1], FORM[2], FORM[3])
    edge:SetPoint("TOPLEFT", x, y)
    edge:SetSize(w, h)
    local inside = fill(note, "OVERLAY", 1, 0.95, 0.62)
    inside:SetPoint("TOPLEFT", x + 1, y - 1)
    inside:SetSize(w - 2, h - 2)
    local small = text(note, 11, FORM)
    small:SetPoint("TOPLEFT", x + 6, y - 4)
    small:SetText(label)
    local value = text(note, 15, INK)
    value:SetPoint("TOPLEFT", x + 8, y - 19)
    value:SetWidth(w - 16)
    return value
end

local function createNote()
    note = CreateFrame("Frame", "AzerothSeucheNote", UIParent)
    note:SetSize(NOTE_W, NOTE_H)
    note:SetScale(math.min(1, (UIParent:GetHeight() - 20) / NOTE_H))
    note:SetPoint("CENTER", 0, 20)
    note:SetFrameStrata("DIALOG")
    note:SetToplevel(true)
    note:EnableMouse(true)
    tinsert(UISpecialFrames, "AzerothSeucheNote")
    fill(note, "BACKGROUND", FORM[1], FORM[2], FORM[3]):SetAllPoints()
    local paper = fill(note, "BORDER", 0.99, 0.89, 0.42)
    paper:SetPoint("TOPLEFT", 3, -3)
    paper:SetPoint("BOTTOMRIGHT", -3, 3)
    local title = text(note, 24, INK)
    title:SetPoint("TOPLEFT", 22, -18)
    title:SetText(L.NOTE_TITLE)
    local form = text(note, 13, FORM)
    form:SetPoint("TOPLEFT", 22, -48)
    form:SetText(L.NOTE_FORM)
    local close = CreateFrame("Button", nil, note, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    close:SetScript("OnClick", function() note:Hide() end)

    field(22, -72, 374, 42, L.NOTE_INSURANCE[1]):SetText(L.NOTE_INSURANCE[2])
    note.patient = field(404, -72, 374, 42, L.NOTE_PATIENT)
    note.version = field(22, -122, 374, 42, L.NOTE_SINCE)
    field(404, -122, 374, 42, L.NOTE_UNTIL[1]):SetText(L.NOTE_UNTIL[2])
    -- Kästchen zum Ankreuzen. "Geheilt" bleibt leer.
    for i, label in ipairs(L.NOTE_BOXES) do
        local x = 22 + (i - 1) * 191
        local edge = fill(note, "ARTWORK", FORM[1], FORM[2], FORM[3])
        edge:SetPoint("TOPLEFT", x, -176)
        edge:SetSize(16, 16)
        local inside = fill(note, "OVERLAY", 1, 0.95, 0.62)
        inside:SetPoint("TOPLEFT", x + 1, -177)
        inside:SetSize(14, 14)
        if i ~= 2 then
            local mark = text(note, 15, INK)
            mark:SetPoint("TOPLEFT", x + 4, -175)
            mark:SetText("x")
        end
        local caption = text(note, 13, INK)
        caption:SetPoint("TOPLEFT", x + 22, -177)
        caption:SetText(label)
    end
    field(22, -204, 756, 42, L.NOTE_DIAGNOSIS):SetText(L.NEWS.diagnosis)
    local findings = field(22, -254, 756, 178, L.NOTE_FINDINGS)
    findings:SetSpacing(4)
    findings:SetText("- " .. table.concat(L.NEWS.findings, "\n- "))
    field(22, -440, 480, 42, L.NOTE_THERAPY):SetText(L.NEWS.therapy)
    local small = text(note, 11, FORM)
    small:SetPoint("TOPLEFT", 524, -470)
    small:SetText(L.NOTE_SIGNATURE)
    local signature = text(note, 24, { 0.1, 0.15, 0.5 })
    signature:SetFont("Fonts\\MORPHEUS.TTF", 24, "")
    signature:SetPoint("TOPLEFT", 524, -442)
    signature:SetText(L.NOTE_DOCTOR)
    local stamp = note:CreateTexture(nil, "OVERLAY", nil, 7)
    stamp:SetSize(84, 84)
    stamp:SetPoint("TOPLEFT", 690, -406)
    stamp:SetTexture(MEDIA .. "stamp")
    local ok = paperButton(note, 374, function() note:Hide() end, true)
    ok:SetPoint("BOTTOMLEFT", 22, 22)
    ok.text:SetText(L.NOTE_OK)
    note.ok = ok
    note.never = paperButton(note, 374, function()
        ns.Options().news = not ns.Options().news
        UI.OpenNews()
    end, true)
    note.never:SetPoint("BOTTOMRIGHT", -22, 22)
end

function UI.OpenNews()
    if not note then createNote() end
    ns.DB().newsSeen = ns.VERSION
    note.patient:SetText(ns.UnitFull("player") or "?")
    note.version:SetText("Version " .. ns.VERSION)
    note.never.text:SetText(ns.Options().news and L.NOTE_NEVER or L.NOTE_AGAIN)
    note:Show()
end

-- Nach einem Update genau einmal, und nicht mitten im Kampf
function UI.ShowNews()
    if ns.DB().newsSeen == ns.VERSION or not ns.Options().news then return end
    if InCombatLockdown() then return C_Timer.After(5, UI.ShowNews) end
    ns.Effects.Sound("coin")
    UI.OpenNews()
end

function UI.Create()
    createButton()
    createCard()
    createLegend()
    createBook()
    createSheet()
    createLab()
    createMini()
    UI.UpdateButton()
end
