-- Azeroth-Seuche: eine Seuche pro Gebiet und pro Volk
-- Nummern ab 201 (Gebiete) und 301 (Völker): nie ändern, neue nur anhängen.
local _, ns = ...
local L, Diseases = ns.L, ns.Diseases
local DE = GetLocale() == "deDE"
local GERMS = "Interface\\AddOns\\AzerothSeuche\\Media\\Germs\\"

ns.Kalimdor, ns.East, ns.Races, ns.ZoneByMap, ns.RaceDisease = {}, {}, {}, {}, {}

local function add(id, r, g, b, sound, fx, emote, de, en)
    local t = DE and de or en
    local d = { key = "W" .. id, rarity = 2, minutes = 15, icon = GERMS .. id, color = { r, g, b }, sound = sound, fx = fx, emote = emote,
        types = {}, name = t[1], text = t[2], symptoms = t[3], cries = t[4] }
    Diseases[id] = d
    return d
end

-- Name des Gebiets in der Sprache des Spiels
function ns.ZoneName(map)
    local info = ns.Read(C_Map.GetMapInfo, map)
    return info and info.name or "?"
end

-- list: Kontinent, map: Kartennummer, high: Gebiet ab etwa Stufe 45
local function Z(list, id, map, high, ...)
    local d = add(id, ...)
    d.map = map
    if high then d.rarity = 3 end
    list[#list + 1] = id
    ns.ZoneByMap[map] = id
end

local function R(id, race, raceDE, raceEN, ...)
    local d = add(id, ...)
    d.race = DE and raceDE or raceEN
    ns.Races[#ns.Races + 1] = id
    ns.RaceDisease[race] = id
end

local K, E = ns.Kalimdor, ns.East
Z(K, 201, 1411, false, 0.85, 0.44, 0.23, "achoo", "sand", "SNEEZE",
    { "Roter Staubschnupfen", "Alles ist rot: der Boden, die Nase, das Taschentuch.", { "Rote Nase", "Sand in jeder Ritze", "Niest kleine Staubwolken" }, { "HATSCHI! Roter Staub!", "Sand. Überall Sand.", "Wer hat das Meer versteckt?" } },
    { "Red Dust Sniffles", "Everything is red: the ground, your nose, the hanky.", { "Red nose", "Sand in every crack", "Sneezes tiny dust clouds" }, { "ACHOO! Red dust!", "Sand. Sand everywhere.", "Who hid the ocean?" } })
Z(K, 202, 1412, false, 0.73, 0.54, 0.29, "toot", nil, "BURP",
    { "Kodo-Rülpser", "Klingt wie eine ganze Herde, kommt aber nur aus dir.", { "Donnernder Bauch", "Grasflecken am Kinn", "Herden folgen dir" }, { "*BÖÖÖRPS*", "Das war das Kodo!", "Saftig, dieses Gras." } },
    { "Kodo Burps", "Sounds like a whole herd, but it is only you.", { "Thundering belly", "Grass stains on the chin", "Herds follow you" }, { "*BUUURP*", "That was the kodo!", "Juicy grass, this." } })
Z(K, 203, 1413, false, 0.88, 0.70, 0.24, "pop", nil, "TALK",
    { "Brachland-Chateritis", "Du redest ohne Pause. Niemand hat gefragt.", { "Fragt nach Mankriks Frau", "Antwortet sich selbst", "Spricht in Großbuchstaben" }, { "Wo ist Mankriks Frau?", "HALLO??", "Weiß jemand, wo ... ach egal." } },
    { "Barrens Chatteritis", "You cannot stop talking. Nobody asked.", { "Asks for Mankrik's wife", "Answers own questions", "Talks in capital letters" }, { "Where is Mankrik's wife?", "HELLO??", "Does anyone know ... never mind." } })
Z(K, 204, 1438, false, 0.60, 0.42, 0.88, "hiccup", "spin", "COWER",
    { "Wipfelschwindel", "Der Baum ist sehr hoch. Dein Magen weiß das.", { "Weiche Knie", "Umarmt jeden Ast", "Schaut nie nach unten" }, { "Nicht runterschauen!", "Wer baut Häuser auf Bäume?", "Ich halte mich nur kurz fest." } },
    { "Treetop Vertigo", "The tree is very tall. Your stomach knows.", { "Wobbly knees", "Hugs every branch", "Never looks down" }, { "Do not look down!", "Who builds houses on trees?", "Just holding on for a second." } })
Z(K, 205, 1439, false, 0.50, 0.64, 0.71, "yawn", "fog", "CONFUSED",
    { "Nebel im Kopf", "In deinem Kopf ist es so neblig wie an der Küste.", { "Verläuft sich im Gasthaus", "Nasse Socken", "Grüßt Eulen mit Namen" }, { "Wo bin ich?", "Ist da jemand? Oder ein Baum?", "Meine Socken sind nass." } },
    { "Foggy Head", "It is as foggy in your head as on the coast.", { "Gets lost inside inns", "Wet socks", "Greets owls by name" }, { "Where am I?", "Is someone there? Or a tree?", "My socks are wet." } })
Z(K, 206, 1440, false, 0.37, 0.68, 0.35, "groan", nil, "ANGRY",
    { "Waldzwist-Jucken", "Elfen und Orcs kratzen sich hier an derselben Stelle.", { "Streitet mit Bäumen", "Harz an den Fingern", "Misstraut jedem Busch" }, { "Das ist MEIN Baum!", "Nein, meiner!", "*kratz*" } },
    { "Timber Feud Itch", "Elves and orcs scratch the very same spot here.", { "Argues with trees", "Sticky fingers", "Distrusts every bush" }, { "That is MY tree!", "No, mine!", "*scratch*" } })
Z(K, 207, 1441, false, 0.85, 0.54, 0.31, "hiccup", "spin", "COWER",
    { "Aufzug-Angst", "Der Aufzug kommt gleich. Oder auch nicht.", { "Zählt Sekunden am Abgrund", "Springt immer zu früh", "Vermisst Treppen" }, { "Ist er schon da?", "JETZT! ... Nein.", "Ich nehme die Treppe." } },
    { "Elevator Anxiety", "The elevator is coming. Or maybe not.", { "Counts seconds at the edge", "Always jumps too early", "Misses stairs" }, { "Is it here yet?", "NOW! ... No.", "I will take the stairs." } })
Z(K, 208, 1442, false, 0.66, 0.47, 0.29, "achoo", "sand", "COUGH",
    { "Sägemehlhusten", "Die Goblins sägen, und du hustest.", { "Späne im Haar", "Zuckt bei jedem Knacken", "Riecht nach frischem Brett" }, { "*hust* Baum fällt!", "Das war mal ein Wald.", "Riecht nach Fichte." } },
    { "Sawdust Cough", "The goblins saw, and you cough.", { "Shavings in your hair", "Flinches at every crack", "Smells like a fresh plank" }, { "*cough* Timber!", "This used to be a forest.", "Smells like pine." } })
Z(K, 209, 1443, false, 0.60, 0.60, 0.58, "groan", "fog", "SIGH",
    { "Graue Laune", "Hier ist alles grau. Sogar deine gute Laune.", { "Seufzt im Takt", "Findet Farben verdächtig", "Zählt Knochen am Weg" }, { "Grau. Noch mehr Grau.", "Früher war alles bunter.", "Schöner Knochen. Auch grau." } },
    { "Grey Mood", "Everything is grey here. Even your good mood.", { "Sighs in rhythm", "Distrusts colors", "Counts bones by the road" }, { "Grey. More grey.", "It used to be more colorful.", "Nice bone. Also grey." } })
Z(K, 210, 1444, false, 0.91, 0.89, 0.85, "growl", nil, "SCRATCH",
    { "Yeti-Fellwuchs", "Dir wachsen Haare, wo vorher Haltung war.", { "Braucht drei Bürsten", "Verstopfte Stiefel", "Knurrt beim Kämmen" }, { "Wer hat meine Bürste?", "*kratz* Schon wieder länger!", "Heute früh war ich noch glatt." } },
    { "Yeti Fur Growth", "Hair grows where your dignity used to be.", { "Needs three brushes", "Clogged boots", "Growls when combed" }, { "Who took my brush?", "*scratch* Longer again!", "I was smooth this morning." } })
Z(K, 211, 1445, false, 0.37, 0.56, 0.35, "gurgle", "rain", "SHIVER",
    { "Schmatzender Sumpffuß", "Es schmatzt bei jedem Schritt. Der Boden ist es nicht.", { "Atmende Stiefel", "Frösche als Untermieter", "Quietscht beim Schleichen" }, { "*schmatz*", "War das ein Krokodil?", "Meine Stiefel atmen." } },
    { "Squelchy Swamp Foot", "Every step squelches. It is not the ground.", { "Breathing boots", "Frogs as lodgers", "Squeaks when sneaking" }, { "*squelch*", "Was that a crocodile?", "My boots are breathing." } })
Z(K, 212, 1446, true, 0.94, 0.75, 0.32, "pop", "heat", "THIRSTY",
    { "Fata-Morgana-Fieber", "Du siehst eine Oase. Es ist ein Goblin mit Preisliste.", { "Winkt Kakteen zu", "Trinkt aus leeren Flaschen", "Feilscht mit Dünen" }, { "Wasser! ... Nein, Sand.", "Da vorn ist eine Taverne!", "Warum winkt der Kaktus?" } },
    { "Mirage Fever", "You see an oasis. It is a goblin with a price list.", { "Waves at cacti", "Drinks from empty bottles", "Haggles with dunes" }, { "Water! ... No, sand.", "There is a tavern ahead!", "Why is that cactus waving?" } })
Z(K, 213, 1447, true, 0.82, 0.54, 0.29, "wind", nil, "LONELY",
    { "Einsamkeitskoller", "Hier ist niemand. Du redest trotzdem.", { "Freundet sich mit Steinen an", "Winkt dem eigenen Schatten", "Deckt für zwei" }, { "Hallo? ... Hallo?", "Endlich Ruhe. Zu viel Ruhe.", "Wir verstehen uns, Stein." } },
    { "Cabin Fever", "Nobody is here. You keep talking anyway.", { "Befriends rocks", "Waves at own shadow", "Sets the table for two" }, { "Hello? ... Hello?", "Finally quiet. Too quiet.", "We get along, rock." } })
Z(K, 214, 1448, true, 0.50, 0.82, 0.13, "achoo", "dark", "SNEEZE",
    { "Teufelsschleim-Niesen", "Dein Taschentuch leuchtet im Dunkeln.", { "Grün leuchtende Nase", "Ätzt Löcher ins Hemd", "Pflanzen weichen aus" }, { "HATSCHI! Ups, es leuchtet.", "Das ist kein Moos.", "Nicht anfassen!" } },
    { "Fel Slime Sneezes", "Your hanky glows in the dark.", { "Glowing green nose", "Burns holes in shirts", "Plants lean away" }, { "ACHOO! Oops, it glows.", "That is not moss.", "Do not touch!" } })
Z(K, 215, 1449, true, 0.31, 0.68, 0.42, "growl", nil, "ROAR",
    { "Dino-Kurzarm", "Deine Arme fühlen sich plötzlich viel zu kurz an.", { "Kommt nirgends mehr dran", "Brüllt beim Essen", "Stampft statt zu gehen" }, { "Ich komm nicht dran!", "ROAAAR! ... Entschuldigung.", "Kann mich jemand kratzen?" } },
    { "Dino Short Arms", "Your arms suddenly feel far too short.", { "Cannot reach anything", "Roars while eating", "Stomps instead of walking" }, { "I cannot reach it!", "ROAAAR! ... Excuse me.", "Could someone scratch me?" } })
Z(K, 216, 1450, true, 0.44, 0.53, 0.85, "yawn", "dark", "YAWN",
    { "Druidenschlaf", "Nur noch fünf Minuten. Also etwa tausend Jahre.", { "Gähnt auf Bärenart", "Moos auf der Schulter", "Schläft im Stehen" }, { "*gähn*", "Weckt mich zum Mondfest.", "Psst, die Bären schlafen." } },
    { "Druid's Slumber", "Just five more minutes. So about a thousand years.", { "Yawns like a bear", "Moss on the shoulder", "Sleeps standing up" }, { "*yawn*", "Wake me for the Lunar Festival.", "Shh, the bears are asleep." } })
Z(K, 217, 1451, true, 0.79, 0.64, 0.23, "buzz", "sand", "SCRATCH",
    { "Käferkribbeln", "Es krabbelt genau da, wo du nicht hinkommst.", { "Zuckt grundlos", "Summt im Schlaf", "Klopft Kissen aus" }, { "Da krabbelt was!", "*summ*", "Runter von mir!" } },
    { "Bug Tingles", "It crawls exactly where you cannot reach.", { "Twitches for no reason", "Hums while asleep", "Beats every pillow" }, { "Something is crawling!", "*buzz*", "Get off me!" } })
Z(K, 218, 1452, true, 0.62, 0.85, 0.94, "shiver", "frost", "SHIVER",
    { "Klirrender Schnupfen", "Deine Nase läuft nicht mehr. Sie ist eingefroren.", { "Eiszapfen an der Nase", "Klappernde Zähne", "Umarmt Lagerfeuer" }, { "B-b-b-brrr!", "Meine Nase klirrt.", "K-k-kakao, bitte." } },
    { "Tinkling Cold", "Your nose stopped running. It froze.", { "Icicles on the nose", "Chattering teeth", "Hugs campfires" }, { "B-b-b-brrr!", "My nose is tinkling.", "C-c-cocoa, please." } })
Z(K, 219, 2482, true, 0.50, 0.75, 0.42, "pop", nil, "CRY",
    { "Weltenbaum-Splitter", "Du hast den Weltenbaum berührt. Er hat zurückgepiekst.", { "Ein sehr alter Splitter", "Ehrfürchtiges Humpeln", "Spricht mit Rinde" }, { "Autsch, Geschichte!", "Der ist zehntausend Jahre alt.", "Nicht ziehen!" } },
    { "World Tree Splinter", "You touched the World Tree. It poked back.", { "One very old splinter", "Reverent limping", "Talks to bark" }, { "Ouch, history!", "It is ten thousand years old.", "Do not pull!" } })
Z(K, 220, 2652, false, 0.71, 0.60, 0.88, "yawn", "fog", "CONFUSED",
    { "Uralte Vergesslichkeit", "Du hast etwas Wichtiges vergessen. Vor sehr langer Zeit.", { "Sucht die Brille auf der Nase", "Beginnt Sätze ohne ...", "Kennt nur alte Witze" }, { "Was wollte ich gerade?", "Es lag mir auf der Zunge.", "Wer seid Ihr noch mal?" } },
    { "Ancient Forgetfulness", "You forgot something important. A very long time ago.", { "Looks for glasses while wearing them", "Starts sentences without ...", "Only knows old jokes" }, { "What was I about to do?", "It was on the tip of my tongue.", "Who are you again?" } })
Z(K, 221, 2521, false, 0.66, 0.86, 0.94, "wind", "spin", "COWER",
    { "Schwebekrankheit", "Die Insel schwebt. Dein Frühstück jetzt auch.", { "Grüne Gesichtsfarbe", "Hält sich an Gras fest", "Rülpst Wolken" }, { "Wir schweben?!", "Mein Frühstück steigt.", "Bloß nicht springen!" } },
    { "Floating Sickness", "The island floats. Now your breakfast does too.", { "Green face", "Holds on to the grass", "Burps clouds" }, { "We are floating?!", "My breakfast is rising.", "Nobody jump!" } })
Z(E, 222, 1416, false, 0.78, 0.83, 0.91, "shiver", "frost", "FLEX",
    { "Gipfel-Größenwahn", "Du stehst oben, und alle sollen es wissen.", { "Posiert auf jedem Hügel", "Erwartet Applaus", "Spricht nur bergab" }, { "Ich bin der König des Berges!", "Applaus, bitte!", "Von hier sehe ich mein Haus!" } },
    { "Summit Megalomania", "You are at the top, and everyone should know.", { "Poses on every hill", "Expects applause", "Only talks downhill" }, { "I am king of the mountain!", "Applause, please!", "I can see my house from here!" } })
Z(E, 223, 1417, false, 0.85, 0.75, 0.29, "pop", nil, "CHARGE",
    { "Flaggenfieber", "Du siehst eine Flagge und musst sie haben.", { "Rennt auf Fahnen zu", "Zählt laut Ressourcen", "Bewacht Sägewerke" }, { "Sägewerk! SÄGEWERK!", "Wer verteidigt?", "Meine Flagge!" } },
    { "Flag Fever", "You see a flag and you must have it.", { "Runs at banners", "Counts resources aloud", "Guards lumber mills" }, { "Lumber mill! LUMBER MILL!", "Who is defending?", "My flag!" } })
Z(E, 224, 1418, false, 0.75, 0.57, 0.35, "achoo", "heat", "COUGH",
    { "Ödland-Staubmund", "Du hustest inzwischen kleine Fossilien.", { "Knirschende Zähne", "Findet überall Zähne", "Spuckt Sandburgen" }, { "*hust* War das ein Zahn?", "Ich spucke Sand.", "Wasser? Nie gehört." } },
    { "Badlands Dust Mouth", "By now you are coughing up small fossils.", { "Gritty teeth", "Finds teeth everywhere", "Spits sandcastles" }, { "*cough* Was that a tooth?", "I am spitting sand.", "Water? Never heard of it." } })
Z(E, 225, 1419, true, 0.82, 0.29, 0.23, "groan", "tunnel", "STARE",
    { "Portal-Starren", "Du starrst ins Portal. Das Portal starrt zurück.", { "Blinzelt nicht mehr", "Klopft an Dimensionen", "Grüßt Dämonen" }, { "Es hat geblinzelt!", "Nur mal kurz reinschauen.", "Klopf, klopf." } },
    { "Portal Stare", "You stare into the portal. It stares back.", { "Stopped blinking", "Knocks on dimensions", "Greets demons" }, { "It blinked!", "Just a quick peek.", "Knock, knock." } })
Z(E, 226, 1420, false, 0.60, 0.66, 0.54, "groan", "dark", "CRY",
    { "Friedhofsblässe", "Die Farbe ist weg. Der Geruch ist geblieben.", { "Blass bis durchsichtig", "Lobt Grabsteine", "Mag nur welke Blumen" }, { "Ich war schon mal lebendiger.", "Riecht nach Zuhause.", "Schöner Grabstein!" } },
    { "Graveyard Pallor", "The color is gone. The smell stayed.", { "Pale to see-through", "Compliments gravestones", "Only likes wilted flowers" }, { "I have been livelier.", "Smells like home.", "Lovely gravestone!" } })
Z(E, 227, 1421, false, 0.54, 0.58, 0.72, "howl", "dark", "ROAR",
    { "Mitternachts-Heulen", "Bei Vollmond heulst du. Bei Halbmond auch.", { "Zerrissene Hemden", "Jagt Stöckchen", "Haare auf den Zehen" }, { "Auuuuuh!", "Wer hat mein Hemd zerrissen?", "Ist heute Vollmond?" } },
    { "Midnight Howling", "You howl at full moon. At half moon too.", { "Torn shirts", "Chases sticks", "Hairy toes" }, { "Awoooo!", "Who tore my shirt?", "Is it full moon tonight?" } })
Z(E, 228, 1422, true, 0.79, 0.48, 0.16, "gurgle", nil, "BURP",
    { "Kesselbauch", "In dir brodelt es wie in einem Seuchenkessel.", { "Blubbert beim Reden", "Dampf aus den Ohren", "Lässt niemanden umrühren" }, { "*blubb*", "Nicht umrühren!", "Das köchelt noch." } },
    { "Cauldron Belly", "You are bubbling like a plague cauldron.", { "Bubbles while talking", "Steam from the ears", "Lets nobody stir" }, { "*blub*", "Do not stir!", "Still simmering." } })
Z(E, 229, 1423, true, 0.69, 0.54, 0.35, "groan", "fog", "DROOL",
    { "Zombie-Gang", "Du schlurfst, stöhnst und findest das ganz normal.", { "Schlurft im Kreis", "Arme immer nach vorn", "Kommt überall zu spät" }, { "Uuuuh ...", "Immer mit der Ruhe.", "Wo geht es nach Stratholme?" } },
    { "Zombie Shuffle", "You shuffle and moan and find it perfectly normal.", { "Shuffles in circles", "Arms always forward", "Late for everything" }, { "Uuuuh ...", "Take it easy.", "Which way to Stratholme?" } })
Z(E, 230, 1424, false, 0.42, 0.66, 0.35, "pop", nil, "CHARGE",
    { "Süderstade-Rauferei", "Du wolltest nur angeln. Jetzt ist hier Krieg.", { "Rennt sinnlos hin und her", "Ruft nach Verstärkung", "Angelt mit dem Schwert" }, { "AUF NACH SÜDERSTADE!", "Nein, nach Tarrens Mühle!", "Ich wollte doch nur angeln!" } },
    { "Southshore Scuffle", "You only wanted to fish. Now it is war.", { "Runs back and forth", "Calls for backup", "Fishes with a sword" }, { "TO SOUTHSHORE!", "No, to Tarren Mill!", "I just wanted to fish!" } })
Z(E, 231, 1425, true, 0.85, 0.72, 0.47, "achoo", nil, "SNEEZE",
    { "Greifenfeder-Kitzeln", "Dich kitzelt etwas. Es hat Flügel und schlechte Laune.", { "Federn im Frühstück", "Krächzt beim Lachen", "Will auf hohe Dächer" }, { "HATSCHI! Federn!", "Kraah? Kraah!", "Hihi, das kitzelt!" } },
    { "Gryphon Feather Tickle", "Something tickles you. It has wings and a bad temper.", { "Feathers in breakfast", "Squawks when laughing", "Wants on high roofs" }, { "ACHOO! Feathers!", "Kraah? Kraah!", "Hehe, that tickles!" } })
Z(E, 232, 1426, false, 0.72, 0.88, 0.94, "shiver", "frost", "SHIVER",
    { "Eisbart", "Du hattest nie einen Bart. Jetzt ist er vereist.", { "Klirrt beim Nicken", "Bier wird zu Bier am Stiel", "Schnee in den Taschen" }, { "Mein Bart klirrt!", "Ein Heißgetränk, bitte!", "Ich hatte doch gar keinen Bart!" } },
    { "Icebeard", "You never had a beard. Now it is frozen.", { "Tinkles when nodding", "Ale turns into ale on a stick", "Snow in the pockets" }, { "My beard is tinkling!", "A hot drink, please!", "I never even had a beard!" } })
Z(E, 233, 1427, true, 0.88, 0.38, 0.16, "achoo", "heat", "COUGH",
    { "Rußnase", "Du niest schwarz. Die Wände sind jetzt Kunst.", { "Schwarze Taschentücher", "Glühende Ohren", "Hinterlässt Handabdrücke" }, { "HATSCHI! Oh, schönes Muster.", "Riecht nach Grill.", "Mir ist warm. Sehr warm." } },
    { "Soot Nose", "You sneeze black. The walls are art now.", { "Black hankies", "Glowing ears", "Leaves handprints" }, { "ACHOO! Oh, nice pattern.", "Smells like a grill.", "I am warm. Very warm." } })
Z(E, 234, 1428, true, 0.94, 0.35, 0.10, "groan", "heat", "BURP",
    { "Drachen-Sodbrennen", "Scharf gegessen? Nein, nur tief eingeatmet.", { "Funken beim Rülpsen", "Angesengte Augenbrauen", "Zündet Kerzen aus Versehen an" }, { "*rülps* War das Feuer?", "Milch! Schnell!", "Vorsicht, heiß!" } },
    { "Dragon Heartburn", "Spicy food? No, you just breathed in.", { "Sparks when burping", "Singed eyebrows", "Lights candles by accident" }, { "*burp* Was that fire?", "Milk! Quick!", "Careful, hot!" } })
Z(E, 235, 1429, false, 0.50, 0.75, 0.35, "growl", nil, "COWER",
    { "Hoggerphobie", "Egal wie stark du bist: Bei Hogger wirst du nervös.", { "Zuckt bei Hyänenlachen", "Zählt Mitstreiter doppelt", "Versteckt seine Kerzen" }, { "War das Hogger?!", "Suche Gruppe für Hogger!", "Niemand nimmt meine Kerze!" } },
    { "Hoggerphobia", "No matter how strong you are, Hogger makes you nervous.", { "Flinches at gnoll laughter", "Counts allies twice", "Hides the candles" }, { "Was that Hogger?!", "Looking for group: Hogger!", "Nobody takes my candle!" } })
Z(E, 236, 1430, true, 0.54, 0.53, 0.69, "wind", "dark", "SHIVER",
    { "Kalter Nacken", "Jemand atmet hinter dir. Dreh dich bloß nicht um.", { "Gänsehaut im Sitzen", "Schaut nie nach hinten", "Zählt Raben" }, { "Wer war das?", "Da ist niemand ... oder?", "Hinter dir! ... Reingefallen." } },
    { "Cold Neck", "Someone is breathing behind you. Do not turn around.", { "Goosebumps while sitting", "Never looks back", "Counts ravens" }, { "Who was that?", "Nobody there ... right?", "Behind you! ... Just kidding." } })
Z(E, 237, 1431, false, 0.48, 0.48, 0.75, "howl", "dark", "YAWN",
    { "Dämmerwald-Dauernacht", "Es ist Mittag. Hier merkt das nur keiner.", { "Verwechselt Tag und Nacht", "Misstraut Bäumen", "Schläft nur mit Laterne" }, { "Ist es schon Morgen?", "Der Baum hat geschaut!", "Licht! Wer hat Licht?" } },
    { "Duskwood Endless Night", "It is noon. Nobody here can tell.", { "Mixes up day and night", "Distrusts trees", "Sleeps with a lantern" }, { "Is it morning yet?", "That tree looked at me!", "Light! Who has a light?" } })
Z(E, 238, 1432, false, 0.29, 0.60, 0.82, "gurgle", "rain", "SHIVER",
    { "Staudamm-Blase", "Der Damm hält. Bei dir ist das nicht so sicher.", { "Überkreuzte Beine", "Kennt jeden Busch", "Hasst Wasserfälle" }, { "Ich muss mal!", "Hält der Damm noch?", "Wo ist der nächste Busch?" } },
    { "Dam Bladder", "The dam is holding. You might not be.", { "Crossed legs", "Knows every bush", "Hates waterfalls" }, { "I need to go!", "Is the dam still holding?", "Where is the nearest bush?" } })
Z(E, 239, 1433, false, 0.78, 0.31, 0.16, "gurgle", nil, "HUNGRY",
    { "Rotkamm-Gulaschsucht", "Du hast an Gulasch gedacht. Jetzt gibt es kein Zurück.", { "Löffel immer griffbereit", "Riecht Töpfe meilenweit", "Soße am Harnisch" }, { "Riecht ihr das auch?", "Noch ein Löffel!", "Wer hat den Deckel geklaut?" } },
    { "Redridge Goulash Craving", "You thought of goulash. There is no way back.", { "Spoon always ready", "Smells pots for miles", "Gravy on the armor" }, { "Do you smell that too?", "One more spoonful!", "Who stole the lid?" } })
Z(E, 240, 1434, false, 0.25, 0.68, 0.48, "coin", nil, "SEARCH",
    { "Seitensammel-Wahn", "Dir fehlt nur noch Seite 14. Dir fehlt immer Seite 14.", { "Durchsucht fremde Taschen", "Sieht überall Raptoren", "Liest nur halbe Bücher" }, { "Suche Seite 14!", "Habe Seite 8 fünfmal!", "Da raschelt ein Schurke!" } },
    { "Page Collector Mania", "You only need page 14. You always need page 14.", { "Searches other people's bags", "Sees raptors everywhere", "Reads half books only" }, { "Looking for page 14!", "Have page 8 five times!", "A rogue is rustling there!" } })
Z(E, 241, 1435, false, 0.42, 0.54, 0.60, "groan", "rain", "CRY",
    { "Trauerkloß", "Du weinst, und der Sumpf steigt.", { "Tränen im Bierkrug", "Tröstet Krokodile", "Hört nur traurige Lieder" }, { "*schluchz*", "Alles ist so nass.", "Sogar die Krokodile weinen." } },
    { "Swamp Sobs", "You cry, and the swamp rises.", { "Tears in the mug", "Comforts crocodiles", "Only likes sad songs" }, { "*sob*", "Everything is so wet.", "Even the crocodiles are crying." } })
Z(E, 242, 1436, false, 0.85, 0.69, 0.29, "buzz", nil, "GROAN",
    { "Erntegolem-Gelenke", "Du quietschst wie ein Erntegolem im Regen.", { "Quietschende Knie", "Mäht beim Gehen", "Trinkt Maschinenöl" }, { "*quietsch*", "Öl! Ich brauche Öl!", "Runter von meinem Feld!" } },
    { "Harvest Golem Joints", "You squeak like a harvest golem in the rain.", { "Squeaky knees", "Mows while walking", "Drinks machine oil" }, { "*squeak*", "Oil! I need oil!", "Get off my field!" } })
Z(E, 243, 1437, false, 0.44, 0.66, 0.35, "gurgle", "rain", "SCRATCH",
    { "Moosrücken", "Auf dir wächst etwas. Es ist grün und freundlich.", { "Muss gegossen werden", "Ein Frosch zahlt Miete", "Riecht nach Waldboden" }, { "Ich habe Moos angesetzt.", "Bitte nicht gießen!", "Da wohnt jetzt ein Frosch." } },
    { "Mossy Back", "Something grows on you. It is green and friendly.", { "Needs watering", "A frog pays rent", "Smells like forest floor" }, { "I have grown moss.", "Please do not water me!", "A frog lives there now." } })
Z(E, 244, 2548, false, 0.35, 0.69, 0.78, "gurgle", "rain", "LISTEN",
    { "Rauschen im Ohr", "Es rauscht. Dabei ist der Fluss drei Hügel weiter.", { "Hört nur die Hälfte", "Wackelt mit dem Kopf", "Boote im Traum" }, { "Wie bitte? Es rauscht!", "Plätscher, plätscher.", "Kann mal jemand abdrehen?" } },
    { "River in the Ear", "You hear rushing water. The river is three hills away.", { "Hears only half", "Shakes the head", "Dreams of boats" }, { "Pardon? It is rushing!", "Splish, splash.", "Could someone turn it off?" } })

R(301, "Orc", "Orcs", "Orcs", 0.42, 0.66, 0.23, "groan", nil, "FLEX",
    { "Zug-Zug-Zwang", "Arbeit, Arbeit. Du kannst nicht mehr aufhören.", { "Hackt grundlos Holz", "Grunzt als Antwort", "Macht nie Pause" }, { "Zug zug!", "Arbeit, Arbeit!", "Feierabend? Was ist das?" } },
    { "Zug Zug Compulsion", "Work, work. You cannot stop anymore.", { "Chops wood for no reason", "Grunts as an answer", "Never takes a break" }, { "Zug zug!", "Work, work!", "Closing time? What is that?" } })
R(302, "Scourge", "Untote", "Undead", 0.66, 0.69, 0.56, "pop", "dark", "DROOL",
    { "Lose Gliedmaßen", "Dein Arm hat gekündigt. Fristlos.", { "Verliert ständig Finger", "Klappert beim Rennen", "Trägt Nadel und Faden" }, { "Hat jemand meinen Kiefer gesehen?", "Der Finger war teuer!", "Hebt das bitte mal auf." } },
    { "Loose Limbs", "Your arm quit. Without notice.", { "Keeps losing fingers", "Rattles when running", "Carries needle and thread" }, { "Has anyone seen my jaw?", "That finger was expensive!", "Pick that up, please." } })
R(303, "Tauren", "Tauren", "Tauren", 0.69, 0.48, 0.29, "moo", nil, "MOO",
    { "Muh-Reflex", "Du wolltest nur Hallo sagen.", { "Muht statt zu grüßen", "Bleibt in Türen stecken", "Kaut stundenlang" }, { "Muuuuh!", "Vorsicht, Hörner!", "Wer baut so kleine Türen?" } },
    { "Moo Reflex", "You only wanted to say hello.", { "Moos instead of greeting", "Gets stuck in doors", "Chews for hours" }, { "Mooooo!", "Mind the horns!", "Who builds doors this small?" } })
R(304, "Troll", "Trolle", "Trolls", 0.25, 0.72, 0.69, "hiccup", nil, "DANCE",
    { "Voodoo-Hüftschwung", "Deine Hüften haben jetzt eigene Pläne.", { "Tanzt beim Einkaufen", "Trommelt auf Helmen", "Sagt zu allem Mann" }, { "Locker bleiben, Mann!", "*trommel* *trommel*", "Die Hüfte macht das allein!" } },
    { "Voodoo Hip Swing", "Your hips have their own plans now.", { "Dances while shopping", "Drums on helmets", "Calls everyone mon" }, { "Stay loose, mon!", "*drum* *drum*", "The hips do it themselves!" } })
R(305, "Human", "Menschen", "Humans", 0.88, 0.75, 0.38, "coin", nil, "SALUTE",
    { "Heldenkomplex", "Du hilfst allen. Auch denen, die nicht gefragt haben.", { "Rettet Katzen vom Boden", "Umhang immer im Wind", "Zwölf Quests zu viel" }, { "Keine Sorge, ich rette Euch!", "Braucht hier jemand Hilfe?", "Das steht auf meiner Liste!" } },
    { "Hero Complex", "You help everyone. Even those who did not ask.", { "Rescues cats from the floor", "Cape always in the wind", "Twelve quests too many" }, { "Do not worry, I will save you!", "Does anyone need help?", "That is on my list!" } })
R(306, "Dwarf", "Zwerge", "Dwarves", 0.85, 0.60, 0.16, "hiccup", "drunk", "DRINK",
    { "Zwergen-Schwips", "Du hast nichts getrunken. Dein Kopf glaubt dir nicht.", { "Die Welt schwankt", "Sieht sich doppelt", "Umarmt fremde Zwerge" }, { "Nur noch einsss!", "Wer dreht da am Berg?", "Ich bin gar nich betrunken!" } },
    { "Dwarven Tipsiness", "You drank nothing. Your head does not believe you.", { "The world is swaying", "Sees double", "Hugs unknown dwarves" }, { "Jusht one more!", "Who is turning the mountain?", "I am not even drunk!" } })
R(307, "NightElf", "Nachtelfen", "Night Elves", 0.63, 0.44, 0.88, "pop", "spin", "DANCE",
    { "Salto-Schluckauf", "Du hüpfst und drehst dich. Du weißt nicht, warum.", { "Salto beim Bezahlen", "Landet immer elegant", "Ohren im Türrahmen" }, { "Hopp! Und noch ein Salto!", "Zehntausend Jahre Übung.", "Ups, schon wieder." } },
    { "Somersault Hiccups", "You hop and spin. You do not know why.", { "Flips while paying", "Always lands gracefully", "Ears stuck in doorways" }, { "Hop! One more flip!", "Ten thousand years of practice.", "Oops, again." } })
R(308, "Gnome", "Gnome", "Gnomes", 0.88, 0.44, 0.69, "pop", nil, "CURIOUS",
    { "Explosive Neugier", "Was macht dieser Knopf? Zu spät.", { "Rauchende Frisur", "Schrauben in der Suppe", "Drückt jeden Knopf" }, { "Was macht der Knopf?", "BUMM! ... Erfolg!", "Zu 80 Prozent sicher!" } },
    { "Explosive Curiosity", "What does this button do? Too late.", { "Smoking hair", "Screws in the soup", "Presses every button" }, { "What does this button do?", "BOOM! ... Success!", "80 percent safe!" } })
R(309, "Skyborne", "Himmelsgeborene", "Skyborne", 0.54, 0.82, 0.94, "wind", "gust", "SHIVER",
    { "Aufwind-Frisur", "Deine Haare stehen nach oben. Der Wind will es so.", { "Kämmen zwecklos", "Hebt beim Niesen ab", "Hört auf jede Böe" }, { "Wer hat das Fenster aufgelassen?", "Meine Haare fliegen!", "Ich hebe gleich ab!" } },
    { "Updraft Hairdo", "Your hair stands up. The wind wants it so.", { "Combing is pointless", "Lifts off when sneezing", "Listens to every gust" }, { "Who left the window open?", "My hair is flying!", "I am about to take off!" } })

-- Völker, denen man in Hauptstädten begegnet
ns.CityRaces = { [1454] = { 301, 304 }, [1456] = { 303 }, [1458] = { 302 }, [1453] = { 305 }, [1455] = { 306, 308 }, [1457] = { 307 }, [2521] = { 309 } }
ns.TIPSY = 306
