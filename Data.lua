-- Azeroth-Seuche: die Krankheiten
-- Die Reihenfolge ist die Nummer im Netz: nie umsortieren, neue nur hinten anhängen.
local _, ns = ...
local DE = GetLocale() == "deDE"
local ICON = "Interface\\Icons\\"

ns.RARITY_COLORS = { { 0.85, 0.85, 0.85 }, { 0.25, 0.9, 0.3 }, { 0.3, 0.55, 1 }, { 1, 0.5, 0.1 }, { 0.75, 0.45, 1 } }

-- Sichtbare Emotes bei Anfällen, wenn "für alle" eingestellt ist
local EMOTES = { RAT = "SNEEZE", MURLOC = "COUGH", GHOUL = "DROOL", BOAR = "FART", SHEEP = "SCRATCH", PANTS = "SHIVER",
    GOBLIN = "GLOAT", HICCUP = "BURP", DEMON = "GROAN", HAKKAR = "COUGH" }

-- types: Kreaturentyp-Nummern, bei denen man sich anstecken kann
-- 1 Wildtier, 2 Drache, 3 Dämon, 4 Elementar, 5 Riese, 6 Untot, 7 Humanoid, 8 Kleintier, 9 Mechanisch
local function D(key, rarity, minutes, icon, color, sound, types, de, en)
    local t = DE and de or en
    return { key = key, rarity = rarity, minutes = minutes, icon = ICON .. icon, color = color, sound = sound,
        types = types, name = t[1], text = t[2], hint = t[3], cries = t[4], symptoms = t[5], emote = EMOTES[key] }
end

ns.Diseases = {
    D("RAT", 1, 20, "INV_Misc_MonsterTail_03", { 0.55, 0.85, 0.2 }, "achoo", { [8] = true, [0] = true },
        { "Kanalratten-Schnupfen", "Die Nase läuft schneller als ein Druide in Reisegestalt.", "Kleine Tiere sind auch nur Virenschleudern.",
            { "HATSCHI!", "*schnief*", "Hat jemand ein Leinentuch?" },
            { "Laufende Nase", "Niesen ohne Vorwarnung", "Heißhunger auf Käse" } },
        { "Sewer Rat Sniffles", "Your nose is running faster than a druid in travel form.", "Critters are germ factories too.",
            { "ACHOO!", "*sniffle*", "Anyone got a linen cloth?" },
            { "Runny nose", "Sneezing without warning", "Craving for cheese" } }),
    D("MURLOC", 1, 20, "INV_Misc_Head_Murloc_01", { 0.2, 0.8, 0.7 }, "gurgle", {},
        { "Murlochusten", "Feuchter Husten mit deutlichem Akzent.", "Wer am Strand gurgelt, ist nicht immer der Bademeister.",
            { "Mrglglgl!", "*blubb*", "Aaaaughibbrgubugbugrguburgle!" },
            { "Gurgeln beim Sprechen", "Leichter Fischgeruch", "Rennt schreiend zu Freunden" } },
        { "Murloc Cough", "A wet cough with a strong accent.", "Not everyone gurgling at the beach is a lifeguard.",
            { "Mrglglgl!", "*blub*", "Aaaaughibbrgubugbugrguburgle!" },
            { "Gurgling while talking", "Faint smell of fish", "Runs screaming to friends" } }),
    D("GHOUL", 1, 20, "Spell_Shadow_RaiseDead", { 0.45, 0.6, 0.3 }, "groan", { [6] = true },
        { "Ghulfäule", "Etwas ist abgefallen. Hoffentlich nichts Wichtiges.", "Umarme keine Untoten.",
            { "Hiiirn ...", "War das mein Ohr?", "*müffel*" },
            { "Lose Ohren", "Strenger Geruch", "Appetit auf Gehirn" } },
        { "Ghoul Rot", "Something fell off. Hopefully nothing important.", "Do not hug the undead.",
            { "Braaains ...", "Was that my ear?", "*reek*" },
            { "Loose ears", "Strong odor", "Appetite for brains" } }),
    D("BOAR", 1, 15, "INV_Misc_Food_15", { 0.7, 0.55, 0.2 }, "toot", { [1] = true },
        { "Eberblähungen", "Die Gruppe hält ab sofort mehr Abstand.", "Wildtiere essen wirklich alles.",
            { "*pffffrt*", "Das war der Eber!", "Fenster auf!" },
            { "Laute Geräusche von hinten", "Einsamkeit in der Gruppe", "Grunzen beim Plündern" } },
        { "Boar Bloat", "Your party will be keeping its distance.", "Beasts really do eat everything.",
            { "*pffffrt*", "That was the boar!", "Open a window!" },
            { "Loud noises from behind", "Loneliness in the party", "Grunting while looting" } }),
    D("SHEEP", 2, 15, "Spell_Nature_Polymorph", { 0.95, 0.9, 0.95 }, "baa", { [1] = true, [8] = true },
        { "Schafspocken", "Es juckt, es ist flauschig, und Gras sieht plötzlich lecker aus.", "Manche Tiere stecken an, wenn man sie nur zählt.",
            { "Mäh!", "Määäh?", "Lecker, Gras." },
            { "Juckende Wolle", "Blöken statt Antworten", "Starrt auf Wiesen" } },
        { "Sheep Pox", "It itches, it is fluffy, and grass suddenly looks tasty.", "Some animals infect you if you merely count them.",
            { "Baa!", "Baaah?", "Mmm, grass." },
            { "Itchy wool", "Bleating instead of answers", "Staring at meadows" } }),
    D("PANTS", 2, 10, "INV_Pants_02", { 0.9, 0.5, 0.6 }, "pop", { [7] = true, [5] = true },
        { "Akute Hosenlosigkeit", "Gefühlt trägst du keine. Alle anderen fühlen es auch.", "Humanoide verlieren öfter mal ihre Kleidung.",
            { "Huch, zugig hier unten!", "Wo ist meine Hose?", "Bitte nicht hinsehen!" },
            { "Kalte Knie", "Zugluft", "Plötzliches Erröten" } },
        { "Acute Pantslessness", "It feels like you are wearing none. Everyone else feels it too.", "Humanoids tend to drop their clothes.",
            { "Oh, drafty down here!", "Where are my pants?", "Please look away!" },
            { "Cold knees", "A constant draft", "Sudden blushing" } }),
    D("GOBLIN", 2, 15, "INV_Misc_Coin_01", { 1, 0.8, 0.2 }, "coin", { [7] = true, [9] = true },
        { "Goblin-Gier", "Du siehst überall Gold. Und Mehrwertsteuer.", "Beute macht krank, vor allem die von anderen.",
            { "Zeit ist Geld, Freund!", "Meins! Alles meins!", "Macht drei Silber fürs Zusehen." },
            { "Zuckende Finger bei Beute", "Stellt für alles Rechnungen", "Goldglanz in den Augen" } },
        { "Goblin Greed", "You see gold everywhere. And sales tax.", "Loot makes you sick, especially other people's.",
            { "Time is money, friend!", "Mine! All mine!", "That is three silver for watching." },
            { "Twitchy fingers near loot", "Sends invoices for everything", "Golden glint in the eyes" } }),
    D("HICCUP", 3, 12, "Spell_Nature_WispSplode", { 0.6, 0.45, 1 }, "hiccup", { [4] = true, [2] = true },
        { "Arkaner Schluckauf", "Jeder Hickser riecht nach verbranntem Mana.", "Elementare und Drachen haben zu viel Magie im Bauch.",
            { "*hicks*", "*HICKS* Tschuldigung.", "Ich wollte gar nicht zaubern!" },
            { "Hicksen im Takt der Magie", "Funken aus der Nase", "Geruch nach verbranntem Mana" } },
        { "Arcane Hiccups", "Every hiccup smells of burnt mana.", "Elementals and dragons have too much magic in their belly.",
            { "*hic*", "*HIC* Excuse me.", "I did not mean to cast that!" },
            { "Hiccups in tune with magic", "Sparks from the nose", "Smell of burnt mana" } }),
    D("DEMON", 3, 12, "Spell_Shadow_SummonImp", { 0.95, 0.3, 0.1 }, "groan", { [3] = true },
        { "Dämonenfieber", "41 Grad. Der Wichtel auf deiner Schulter findet das gemütlich.", "Hexenmeister nennen so etwas ein Haustier.",
            { "Ist das heiß hier!", "Wer hat das gesagt?", "Die Stimmen wollen Kekse." },
            { "Schweißausbrüche", "Stimmen im Ohr", "Kekse verschwinden spurlos" } },
        { "Demon Fever", "106 degrees. The imp on your shoulder finds it cozy.", "Warlocks call those things pets.",
            { "Is it hot in here?", "Who said that?", "The voices want cookies." },
            { "Sweating", "Voices in the ear", "Cookies vanish without a trace" } }),
    D("HAKKAR", 4, 10, "Spell_Shadow_LifeDrain", { 0.85, 0.05, 0.1 }, "groan", {},
        { "Hakkars Andenken", "Geschichte wiederholt sich. Diesmal zum Glück ohne Leichenberge.", "Zwei Krankheiten zugleich vertragen sich nicht immer. Schlechte Patienten und ihr Arzt auch nicht.",
            { "Bloß nicht nach Orgrimmar!", "Haltet Abstand!", "2005 hat angerufen.", "Das ist kein Bug, das ist Geschichte!" },
            { "Rote Flecken", "Drang in volle Hauptstädte", "Alle anderen laufen weg" } },
        { "Hakkar's Souvenir", "History repeats itself. Luckily without the piles of bones.", "Two diseases at once do not always get along. Neither do bad patients and their doctor.",
            { "Do not go to Orgrimmar!", "Keep your distance!", "2005 called.", "It's not a bug, it's history!" },
            { "Red spots", "Urge to visit crowded cities", "Everyone else runs away" } }),
}
ns.MUTATION, ns.STARTERS = 10, { 1, 2, 3, 4 }
