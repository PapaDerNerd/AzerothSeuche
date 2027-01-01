-- Azeroth-Seuche: Doktor Murksels Forschungsaufträge
-- Immer genau ein Auftrag, ohne Frist und ohne Strafe. Alle gehen auch, wenn niemand sonst das Addon hat.
local _, ns = ...
local L, Read = ns.L, ns.Read

local Lab = {}
ns.Lab = Lab

local SWAP_PAUSE = 600          -- so oft darf man den Auftrag tauschen
local RANKS = { 0, 3, 10, 25, 50, 100 }
local ICON = "Interface\\Icons\\INV_Misc_Book_09"

-- goal: wie viele verschiedene, creature/player: liefert Kennung und Namen des Fundes oder nichts
Lab.Tasks = {
    ZONES = { goal = 3, creature = function()
        local _, map = ns.ZoneDisease()
        if map then return map, ns.ZoneName(map) end
    end },
    TYPES = { goal = 4, creature = function(c)
        if c.kind >= 1 and c.kind <= 9 then return c.kind, c.label end
    end },
    BEASTS = { goal = 5, creature = function(c) if c.kind == 1 then return c.name, c.name end end },
    CRITTERS = { goal = 3, creature = function(c) if c.kind == 8 then return c.name, c.name end end },
    MURLOCS = { goal = 3, creature = function(c) if c.murloc then return c.guid, c.name end end },
    RACES = { goal = 3, player = function(unit)
        local name, file = Read(UnitRace, unit)
        return file or name, name
    end },
    SICK = { goal = 1 },
    STAMP = { goal = 1 },
}
local LIST = { "ZONES", "TYPES", "BEASTS", "CRITTERS", "MURLOCS", "RACES", "SICK", "STAMP" }

function Lab.Current() return ns.Me().lab end
function Lab.Done() return ns.DB().research or 0 end

function Lab.Rank(done)
    local rank = 1
    for i, from in ipairs(RANKS) do if (done or Lab.Done()) >= from then rank = i end end
    return L.LAB_RANKS[rank], RANKS[rank + 1], rank
end

-- Weder der laufende noch der vorige Auftrag kommt gleich wieder
local function assign()
    local me = ns.Me()
    local now, pool = me.lab and me.lab.key, {}
    for _, key in ipairs(LIST) do
        if key ~= now and key ~= me.labLast then pool[#pool + 1] = key end
    end
    me.labLast = now
    me.lab = { key = pool[ns.random(#pool)], seen = {}, names = {} }
end

local function finish()
    local me, db = ns.Me(), ns.DB()
    local before = Lab.Rank()
    db.research = Lab.Done() + 1
    -- Zum Dank darf man sich sofort wieder etwas holen
    me.creatureFree = nil
    local result = L.LAB_TASKS[me.lab.key][3]
    assign()
    ns.Effects.Sound("coin")
    ns.Chat(L.LAB_DONE_CHAT:format(result))
    ns.UI.Notice(ICON, L.LAB_DONE, L.DOCTOR, result .. "\n" .. L.LAB_THANKS, { 0.3, 0.9, 0.35 })
    local rank = Lab.Rank()
    if rank ~= before then
        ns.Chat(L.LAB_PROMOTED_CHAT:format(rank))
        ns.UI.Notice(ICON, L.LAB_PROMOTED, rank, L.DOCTOR, { 1, 0.82, 0.2 })
    end
end

-- Trägt einen Fund ein. Ohne lesbare Kennung zählt er nicht.
local function found(id, name)
    local lab = Lab.Current()
    if not lab or id == nil then return end
    id = tostring(id)
    if lab.seen[id] then return ns.Chat(L.LAB_AGAIN:format(name or "?")) end
    lab.seen[id] = true
    lab.names[#lab.names + 1] = name or "?"
    local goal = Lab.Tasks[lab.key].goal
    if #lab.names >= goal then finish()
    else ns.Chat(L.LAB_STEP:format(#lab.names, goal, name or "?")) end
    ns.Changed()
end

function Lab.Creature(c)
    local lab = Lab.Current()
    local check = lab and Lab.Tasks[lab.key].creature
    if check then found(check(c)) end
end

function Lab.Player(unit)
    local lab = Lab.Current()
    local check = lab and Lab.Tasks[lab.key].player
    if check then found(check(unit)) end
end

-- Geschenkte Krankheiten und der eigene Ausbruch als Patient Null zählen nicht
function Lab.Caught(kind, name)
    local lab = Lab.Current()
    if lab and lab.key == "SICK" and kind ~= "starter" and kind ~= "patient" then found(kind, name) end
end

function Lab.Stamped()
    local lab = Lab.Current()
    if lab and lab.key == "STAMP" then found("stamp", L.DOCTOR) end
end

function Lab.Swap()
    local me = ns.Me()
    local wait = (me.labSwap or 0) - time()
    if wait > 0 then return ns.Chat(L.LAB_WAIT:format(math.ceil(wait / 60))) end
    me.labSwap = time() + SWAP_PAUSE
    assign()
    ns.Changed()
end

function Lab.Start()
    local me, db = ns.Me(), ns.DB()
    if not me.lab or not Lab.Tasks[me.lab.key] then assign() end
    if not db.labTold then
        db.labTold = true
        ns.Chat(L.LAB_HELLO)
    end
end
