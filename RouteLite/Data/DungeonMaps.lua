-- RouteLite data, dungeon maps: for each dungeon (each wing), the floors drawn with the game's own map tiles, where
-- you enter, the bosses and the turn-in NPCs inside (x, y: fractions of the map). From Dungeon Journal by Exehn
-- (https://www.curseforge.com/wow/addons/dungeonjournal), used with the author's permission; positions measured in game by
-- its author and community. Built by RouteLite's tools/djmaps.py. Generated file: do not edit by hand.
local _, RL = ...
RL.DATA = RL.DATA or {}
RL.DATA.DMAPS = {
  ["Alcaz Prison"] = {
    { wing = "", floors = { { floor = 1, image = "AlcazPrisonMap", right = 1.0, bottom = 0.668 }, { floor = 2, image = "AlcazPrisonMap2", right = 1.0, bottom = 0.668 } }, entrance = { 1, 0.3531, 0.1604 },
      bosses = { { "Overseer Wrex", 1, 0.6425, 0.3387 }, { "The Questioner", 1, 0.2471, 0.1733 }, { "Tidemistress Ca'zass", 1, 0.3558, 0.715 }, { "Katerina the Cleaner", 2, 0.3905, 0.7153 }, { "Blazeroar", 2, 0.6619, 0.7141 } },
      turnins = {  } },
  },
  ["Blackfathom Deeps"] = {
    { wing = "", floors = { { floor = 1, map = 221, tiles = "Interface\\WorldMap\\BlackFathomDeeps\\BlackFathomDeeps1_" }, { floor = 2, map = 222, tiles = "Interface\\WorldMap\\BlackFathomDeeps\\BlackFathomDeeps2_" }, { floor = 3, map = 223, tiles = "Interface\\WorldMap\\BlackFathomDeeps\\BlackFathomDeeps3_" } }, entrance = { 1, 0.4553, 0.0852 },
      bosses = { { "Ghamoo-ra", 1, 0.3251, 0.6051 }, { "Lady Sarevess", 1, 0.1103, 0.3856 }, { "Gelihast", 1, 0.5408, 0.5757 }, { "Lorgus Jett", 2, 0.3256, 0.7001 }, { "Baron Aquanis", 2, 0.4207, 0.7206 }, { "Twilight Lord Kelris", 2, 0.5253, 0.8105 }, { "Aku'mai", 2, 0.8559, 0.8602 }, { "Old Serra'kis", 3, 0.5855, 0.2909 } },
      turnins = {  } },
  },
  ["Blackmaw Hold"] = {
    { wing = "", floors = { { floor = 1, image = "BlackmawHoldGroveMap", right = 1.0, bottom = 0.668, label = "Blackmaw Grove" }, { floor = 2, image = "BlackmawHoldFesteringGrottoMap", right = 1.0, bottom = 0.668, label = "Festering Grotto" }, { floor = 3, image = "BlackmawHoldGroveMap", right = 1.0, bottom = 0.668, label = "Blackmaw Grove" }, { floor = 4, image = "BlackmawHoldFallenGroveMap", right = 1.0, bottom = 0.668, label = "Depths of the Fallen Grove" }, { floor = 5, image = "BlackmawHoldEldersMap", right = 1.0, bottom = 0.668, label = "Depths of the Elders" }, { floor = 6, image = "BlackmawHoldBurrowMap", right = 1.0, bottom = 0.668, label = "Depths of the Burrow" }, { floor = 7, image = "BlackmawHoldForbiddenMagicMap", right = 1.0, bottom = 0.668, label = "Depths of Forbidden Magic" } }, entrance = { 1, 0.1839, 0.7408 },
      bosses = { { "Impaan the Imprisoner", 1, 0.4242, 0.7007 }, { "Moontouched Wanderer", 1, 0.7432, 0.9063 }, { "Bonesnout the Unbroken", 1, 0.7119, 0.7738 }, { "Withermaw", 2, 0.7152, 0.2695 }, { "Tunnelweb Matriarch", 2, 0.6618, 0.2629 }, { "Unbound Spirit", 4, 0.5857, 0.3509 }, { "Elder Shaman Bloodmane", 5, 0.4478, 0.3632 }, { "Blackmaw Behemoth", 6, 0.5587, 0.3475 }, { "Gortek the Apprentice", 6, 0.5453, 0.5474 }, { "Varrox Bleakhoof", 7, 0.6381, 0.5868 } },
      turnins = {  } },
  },
  ["Blackrock Depths"] = {
    { wing = "", floors = { { floor = 1, map = 242, tiles = "Interface\\WorldMap\\BlackrockDepths\\BlackrockDepths1_" }, { floor = 2, map = 243, tiles = "Interface\\WorldMap\\BlackrockDepths\\BlackrockDepths2_" } }, entrance = { 1, 0.3297, 0.7942 },
      bosses = { { "High Interrogator Gerstahn", 1, 0.4745, 0.9222 }, { "Lord Roccor", 1, 0.5567, 0.6701 }, { "Houndmaster Grebmar", 1, 0.5358, 0.5733 }, { "Bael'Gar", 1, 0.2512, 0.5347 }, { "Lord Incendius", 1, 0.5646, 0.3115 }, { "Fineous Darkvire", 1, 0.6352, 0.2112 }, { "Gorosh the Dervish", 1, 0.5176, 0.6206 }, { "Grizzle", 1, 0.5347, 0.6349 }, { "Eviscerator", 1, 0.5347, 0.6654 }, { "Ok'thor the Breaker", 1, 0.5179, 0.6801 }, { "Anub'shiah", 1, 0.5011, 0.6652 }, { "Hedrum the Creeper", 1, 0.5008, 0.6355 }, { "Pyromancer Loregrain", 2, 0.5499, 0.9485 }, { "Warder Stilgiss", 2, 0.6025, 0.6598 }, { "Lord Incendius", 2, 0.5641, 0.6021 }, { "Fineous Darkvire", 2, 0.6132, 0.5143 }, { "General Angerforge", 2, 0.3634, 0.824 }, { "Golem Lord Argelmach", 2, 0.3649, 0.6517 }, { "Hurley Blackbreath", 2, 0.4701, 0.5968 }, { "Ribbly Screwspigot", 2, 0.4834, 0.5874 }, { "Plugger Spazzring", 2, 0.5002, 0.6112 }, { "Phalanx", 2, 0.5223, 0.6294 }, { "Ambassador Flamelash", 2, 0.5381, 0.4859 }, { "The Seven", 2, 0.5386, 0.2478 }, { "Magmus", 2, 0.7969, 0.1184 }, { "Princess Moira Bronzebeard", 2, 0.9486, 0.1186 }, { "Emperor Dagran Thaurissan", 2, 0.8987, 0.1186 } },
      turnins = {  } },
  },
  ["Blackrock Spire"] = {
    { wing = "Lower", floors = { { floor = 1, map = nil, tiles = "Interface\\WorldMap\\BlackrockSpire\\BlackrockSpire1_" }, { floor = 2, map = nil, tiles = "Interface\\WorldMap\\BlackrockSpire\\BlackrockSpire2_" }, { floor = 3, map = nil, tiles = "Interface\\WorldMap\\BlackrockSpire\\BlackrockSpire3_" }, { floor = 4, map = nil, tiles = "Interface\\WorldMap\\BlackrockSpire\\BlackrockSpire4_" }, { floor = 5, map = nil, tiles = "Interface\\WorldMap\\BlackrockSpire\\BlackrockSpire5_" }, { floor = 6, map = nil, tiles = "Interface\\WorldMap\\BlackrockSpire\\BlackrockSpire6_" } }, entrance = nil,
      bosses = { { "Spirestone Butcher", 2, 0.4993, 0.5824 }, { "Spirestone Battle Lord", 2, 0.356, 0.5764 }, { "Spirestone Lord Magus", 2, 0.3784, 0.6323 }, { "Highlord Omokk", 2, 0.3866, 0.5906 }, { "Shadow Hunter Vosh'gajin", 3, 0.5536, 0.6929 }, { "War Master Voone", 4, 0.5248, 0.5455 }, { "Mor Grayhoof", 4, 0.525, 0.6005 }, { "Mother Smolderweb", 3, 0.6211, 0.7418 }, { "Crystal Fang", 3, 0.6652, 0.7124 }, { "Urok Doomhowl", 1, 0.4549, 0.5579 }, { "Bannok Grimaxe", 3, 0.5254, 0.752 }, { "Burning Felguard", 1, 0.5201, 0.3454 }, { "Quartermaster Zigris", 5, 0.54, 0.8447 }, { "Halycon", 5, 0.3798, 0.8407 }, { "Gizrul the Slavener", 5, 0.3951, 0.7931 }, { "Ghok Bashguud", 6, 0.3582, 0.6 }, { "Overlord Wyrmthalak", 6, 0.5751, 0.6008 } },
      turnins = {  } },
    { wing = "Upper", floors = { { floor = 1, map = nil, tiles = "Interface\\WorldMap\\BlackrockSpire\\BlackrockSpire7_" } }, entrance = { 1, 0.1866, 0.8554 },
      bosses = { { "Pyroguard Emberseer", 1, 0.1312, 0.2896 }, { "Solakar Flamewreath", 1, 0.2267, 0.4166 }, { "Jed Runewatcher", 1, 0.4799, 0.4383 }, { "Goraluk Anvilcrack", 1, 0.4309, 0.4384 }, { "Gyth", 1, 0.616, 0.3945 }, { "Warchief Rend Blackhand", 1, 0.6156, 0.434 }, { "The Beast", 1, 0.7944, 0.5061 }, { "Lord Valthalak", 1, 0.7652, 0.6615 }, { "General Drakkisath", 1, 0.4596, 0.7304 } },
      turnins = {  } },
  },
  ["City of Dalaran"] = {
    { wing = "", floors = { { floor = 1, image = "DalaranUnderbellyMap", right = 1.0, bottom = 0.666 }, { floor = 2, image = "DalaranCityMap", right = 1.0, bottom = 0.666 } }, entrance = { 1, 0.1904, 0.8387 },
      bosses = { { "Atrexis the Grave Knight", 1, 0.5357, 0.5059 }, { "Lyn the Ignored", 1, 0.6806, 0.1775 }, { "Mana Devourer", 2, 0.4163, 0.7309 }, { "Fel Ancient", 2, 0.514, 0.5493 }, { "Unstable Sentinel", 2, 0.6148, 0.4131 }, { "Arcanic Enigma", 2, 0.6693, 0.5036 }, { "Arcane Anomaly", 2, 0.5274, 0.8438 }, { "Shade of the Archmage", 2, 0.5201, 0.2404 } },
      turnins = {  } },
  },
  ["Dire Maul"] = {
    { wing = "East", floors = { { floor = 1, map = 239, tiles = "Interface\\WorldMap\\DireMaul\\DireMaul5_" }, { floor = 2, map = 240, tiles = "Interface\\WorldMap\\DireMaul\\DireMaul6_" } }, entrance = { 1, 0.0694, 0.3932 },
      bosses = { { "Pusillin", 1, 0.7614, 0.4454 }, { "Lethtendris", 1, 0.4386, 0.4817 }, { "Zevrim Thornhoof", 2, 0.5757, 0.7439 }, { "Hydrospawn", 2, 0.5365, 0.7153 }, { "Alzzin the Wildshaper", 2, 0.5662, 0.2888 } },
      turnins = {  } },
    { wing = "North", floors = { { floor = 1, map = 235, tiles = "Interface\\WorldMap\\DireMaul\\DireMaul1_" } }, entrance = { 1, 0.7176, 0.9243 },
      bosses = { { "Guard Mol'dar", 1, 0.6952, 0.7603 }, { "Stomper Kreeg", 1, 0.6224, 0.6478 }, { "Guard Fengus", 1, 0.4948, 0.7807 }, { "Guard Slip'kik", 1, 0.2666, 0.5716 }, { "Captain Kromcrush", 1, 0.3183, 0.5063 }, { "Cho'Rush the Observer", 1, 0.3007, 0.2907 }, { "King Gordok", 1, 0.3197, 0.2297 } },
      turnins = {  } },
    { wing = "West", floors = { { floor = 1, map = 236, tiles = "Interface\\WorldMap\\DireMaul\\DireMaul2_" }, { floor = 2, map = 237, tiles = "Interface\\WorldMap\\DireMaul\\DireMaul3_" }, { floor = 3, map = 238, tiles = "Interface\\WorldMap\\DireMaul\\DireMaul4_" } }, entrance = { 1, 0.9354, 0.507 },
      bosses = { { "Tendris Warpwood", 1, 0.3369, 0.5367 }, { "Illyanna Ravenoak", 1, 0.2035, 0.7762 }, { "Magister Kalendris", 2, 0.3387, 0.4503 }, { "Tsu'zee", 2, 0.3225, 0.1432 }, { "Immol'thar", 3, 0.35, 0.5756 }, { "Prince Tortheldrin", 3, 0.6227, 0.2313 } },
      turnins = {  } },
  },
  ["Excavation Site"] = {
    { wing = "", floors = { { floor = 1, image = "ExcavationSiteMap", right = 1.0, bottom = 0.668 } }, entrance = { 1, 0.8888, 0.2582 },
      bosses = { { "Saltspine", 1, 0.5503, 0.3616 }, { "Shadetooth", 1, 0.2989, 0.4942 }, { "Relic Guardian", 1, 0.3245, 0.6875 }, { "Highland Horror", 1, 0.0824, 0.4059 } },
      turnins = { { "Ardin Grassman", 1, 0.2621, 0.6685 }, { "Daewyn Songblade", 1, 0.0749, 0.4972 } } },
  },
  ["Gnomeregan"] = {
    { wing = "", floors = { { floor = 1, map = 226, tiles = "Interface\\WorldMap\\Gnomeregan\\Gnomeregan1_" }, { floor = 2, map = 227, tiles = "Interface\\WorldMap\\Gnomeregan\\Gnomeregan2_" }, { floor = 3, map = 228, tiles = "Interface\\WorldMap\\Gnomeregan\\Gnomeregan3_" }, { floor = 4, map = 229, tiles = "Interface\\WorldMap\\Gnomeregan\\Gnomeregan4_" } }, entrance = { 1, 0.6425, 0.2784 },
      bosses = { { "Grubbis", 1, 0.7764, 0.6711 }, { "Viscous Fallout", 2, 0.7602, 0.4696 }, { "Electrocutioner 6000", 2, 0.2454, 0.6845 }, { "Crowd Pummeler 9-60", 3, 0.4346, 0.8837 }, { "Mekgineer Thermaplugg", 4, 0.3151, 0.2994 } },
      turnins = {  } },
  },
  ["Hall of Thanes"] = {
    { wing = "", floors = { { floor = 1, image = "HallOfThanesMap", right = 1.0, bottom = 0.668 } }, entrance = { 1, 0.511, 0.9442 },
      bosses = { { "Faldrim Anvilmar", 1, 0.5099, 0.6682 }, { "Magmatus", 1, 0.7482, 0.4781 }, { "Plunder", 1, 0.5109, 0.5154 }, { "Durgen Dirgehammer", 1, 0.5093, 0.1703 } },
      turnins = {  } },
  },
  ["Krol'dok Stronghold"] = {
    { wing = "", floors = { { floor = 1, image = "KroldokMap", right = 1.0, bottom = 0.668 } }, entrance = { 1, 0.2052, 0.8075 },
      bosses = { { "Slavecrusher Grox", 1, 0.2597, 0.7691 }, { "Twilight Commander Zarmok", 1, 0.4105, 0.7293 }, { "War Handler Ashka", 1, 0.6216, 0.5274 }, { "Nar'gurk", 1, 0.3753, 0.5714 }, { "Bossman Toof", 1, 0.6172, 0.4324 }, { "Overlord Mugg", 1, 0.6845, 0.2044 }, { "Kroog", 1, 0.5069, 0.3868 }, { "Tunk", 1, 0.6915, 0.4931 }, { "Zalfan Moonshadow", 1, 0.431, 0.4956 } },
      turnins = {  } },
  },
  ["Maraudon"] = {
    { wing = "", floors = { { floor = 1, map = 280, tiles = "Interface\\WorldMap\\Maraudon\\Maraudon1_" }, { floor = 2, map = 281, tiles = "Interface\\WorldMap\\Maraudon\\Maraudon2_" } }, entrance = { 1, 0.6189, 0.2811 },
      bosses = { { "Noxxion", 1, 0.3625, 0.0984 }, { "Razorlash", 1, 0.1661, 0.3445 }, { "Lord Vyletongue", 1, 0.3787, 0.7047 }, { "Meshlok the Harvester", 1, 0.2467, 0.8744 }, { "Celebras the Cursed", 2, 0.2459, 0.1433 }, { "Landslide", 2, 0.4086, 0.4873 }, { "Tinkerer Gizlock", 2, 0.4846, 0.6863 }, { "Rotgrip", 2, 0.4136, 0.8174 }, { "Princess Theradras", 2, 0.2589, 0.7883 } },
      turnins = { { "Celebras the Redeemed", 2, 0.246, 0.1432 } } },
  },
  ["Ragefire Chasm"] = {
    { wing = "", floors = { { floor = 1, map = 213, tiles = "Interface\\WorldMap\\Ragefire\\Ragefire1_" } }, entrance = { 1, 0.6105, 0.0756 },
      bosses = { { "Oggleflint", 1, 0.5612, 0.3781 }, { "Taragaman the Hungerer", 1, 0.4056, 0.5703 }, { "Jergosh the Invoker", 1, 0.3401, 0.8156 }, { "Bazzalan", 1, 0.423, 0.8422 } },
      turnins = {  } },
  },
  ["Razorfen Downs"] = {
    { wing = "", floors = { { floor = 1, map = 300, tiles = "Interface\\WorldMap\\RazorfenDowns\\RazorfenDowns1_" } }, entrance = { 1, 0.235, 0.1856 },
      bosses = { { "Tuten'kash", 1, 0.59, 0.3429 }, { "Mordresh Fire Eye", 1, 0.861, 0.4674 }, { "Glutton", 1, 0.3454, 0.6645 }, { "Amnennar the Coldbringer", 1, 0.4552, 0.5826 } },
      turnins = {  } },
  },
  ["Razorfen Kraul"] = {
    { wing = "", floors = { { floor = 1, map = 301, tiles = "Interface\\WorldMap\\RazorfenKraul\\RazorfenKraul1_" } }, entrance = { 1, 0.7149, 0.8406 },
      bosses = { { "Roogug", 1, 0.4349, 0.58 }, { "Aggem Thorncurse", 1, 0.8089, 0.5216 }, { "Death Speaker Jargba", 1, 0.877, 0.4198 }, { "Earthcaller Halmgar", 1, 0.4988, 0.4735 }, { "Overlord Ramtusk", 1, 0.5763, 0.3134 }, { "Charlga Razorflank", 1, 0.2218, 0.3132 }, { "Agathelos the Raging", 1, 0.083, 0.6868 } },
      turnins = {  } },
  },
  ["Ruins of Lordaeron"] = {
    { wing = "", floors = { { floor = 1, image = "RuinsOfLordaeronMap", right = 1.0, bottom = 0.668 } }, entrance = { 1, 0.6124, 0.2144 },
      bosses = { { "Witherfang", 1, 0.7048, 0.369 }, { "The Baron", 1, 0.6157, 0.6504 }, { "Viktor the Vile", 1, 0.3768, 0.6652 }, { "The Abandoned", 1, 0.4194, 0.5248 }, { "Bjork", 1, 0.3458, 0.2202 }, { "Rath'mael", 1, 0.4604, 0.6215 }, { "Lordaeron Captain", 1, 0.5006, 0.3006 } },
      turnins = { { "Captain Truman", 1, 0.6124, 0.2724 } } },
  },
  ["Scarlet Monastery"] = {
    { wing = "Armory", floors = { { floor = 1, map = 304, tiles = "Interface\\WorldMap\\ScarletMonastery\\ScarletMonastery3_" } }, entrance = { 1, 0.6105, 0.945 },
      bosses = { { "Herod", 1, 0.7852, 0.1186 } },
      turnins = {  } },
    { wing = "Cathedral", floors = { { floor = 1, map = 305, tiles = "Interface\\WorldMap\\ScarletMonastery\\ScarletMonastery4_" } }, entrance = { 1, 0.6189, 0.9151 },
      bosses = { { "High Inquisitor Fairbanks", 1, 0.5554, 0.2506 }, { "Scarlet Commander Mograine", 1, 0.4905, 0.2851 }, { "High Inquisitor Whitemane", 1, 0.4906, 0.1656 } },
      turnins = {  } },
    { wing = "Graveyard", floors = { { floor = 1, map = 302, tiles = "Interface\\WorldMap\\ScarletMonastery\\ScarletMonastery1_" } }, entrance = { 1, 0.8417, 0.8319 },
      bosses = { { "Interrogator Vishas", 1, 0.7245, 0.6007 }, { "Bloodmage Thalnos", 1, 0.2469, 0.567 } },
      turnins = {  } },
    { wing = "Library", floors = { { floor = 1, map = 303, tiles = "Interface\\WorldMap\\ScarletMonastery\\ScarletMonastery2_" } }, entrance = { 1, 0.1303, 0.246 },
      bosses = { { "Houndmaster Loksey", 1, 0.3022, 0.8463 }, { "Arcanist Doan", 1, 0.8359, 0.7408 } },
      turnins = {  } },
  },
  ["Scholomance"] = {
    { wing = "", floors = { { floor = 1, map = 306, tiles = "Interface\\WorldMap\\ScholomanceOLD\\ScholomanceOLD1_" }, { floor = 2, map = 307, tiles = "Interface\\WorldMap\\ScholomanceOLD\\ScholomanceOLD2_" }, { floor = 3, map = 308, tiles = "Interface\\WorldMap\\ScholomanceOLD\\ScholomanceOLD3_" }, { floor = 4, map = 309, tiles = "Interface\\WorldMap\\ScholomanceOLD\\ScholomanceOLD4_" } }, entrance = { 1, 0.3909, 0.6521 },
      bosses = { { "Kirtonos the Herald", 2, 0.4953, 0.0437 }, { "Marduk Blackpool", 2, 0.4441, 0.6398 }, { "Vectus", 2, 0.4825, 0.6625 }, { "Jandice Barov", 3, 0.543, 0.1464 }, { "Rattlegore", 3, 0.3134, 0.6465 }, { "Instructor Malicia", 2, 0.7079, 0.7393 }, { "Doctor Theolen Krastinov", 2, 0.8513, 0.5319 }, { "Lorekeeper Polkelt", 2, 0.707, 0.3304 }, { "Ras Frostwhisper", 4, 0.4069, 0.8844 }, { "The Ravenian", 4, 0.6755, 0.5212 }, { "Lord Alexei Barov", 4, 0.8448, 0.3089 }, { "Lady Illucia Barov", 4, 0.6709, 0.0616 }, { "Darkmaster Gandling", 4, 0.6829, 0.3027 } },
      turnins = {  } },
  },
  ["Shadowfang Keep"] = {
    { wing = "", floors = { { floor = 1, map = 310, tiles = "Interface\\WorldMap\\ShadowfangKeep\\ShadowfangKeep1_" }, { floor = 2, map = 316, tiles = "Interface\\WorldMap\\ShadowfangKeep\\ShadowfangKeep7_" }, { floor = 3, map = 313, tiles = "Interface\\WorldMap\\ShadowfangKeep\\ShadowfangKeep4_" }, { floor = 4, map = 315, tiles = "Interface\\WorldMap\\ShadowfangKeep\\ShadowfangKeep6_" } }, entrance = { 1, 0.706, 0.6058 },
      bosses = { { "Rethilgore", 1, 0.6703, 0.7155 }, { "Fel Steed / Shadow Charger", 1, 0.3223, 0.5952 }, { "Commander Springvale", 1, 0.2799, 0.6008 }, { "Razorclaw the Butcher", 1, 0.3276, 0.4476 }, { "Baron Silverlaine", 1, 0.1622, 0.8073 }, { "Deathsworn Captain", 2, 0.6305, 0.5251 }, { "Odo the Blindwatcher", 2, 0.5839, 0.8282 }, { "Fenrus the Devourer", 3, 0.5433, 0.5382 }, { "Arugal's Voidwalker", 3, 0.5934, 0.5387 }, { "Wolf Master Nandos", 4, 0.5906, 0.5333 }, { "Archmage Arugal", 4, 0.6253, 0.1915 } },
      turnins = { { "Deathstalker Vincent", 1, 0.5584, 0.6223 } } },
  },
  ["Shaper's Terrace"] = {
    { wing = "", floors = { { floor = 1, image = "ShapersTerraceMap", right = 1.0, bottom = 0.668 } }, entrance = { 1, 0.2385, 0.6936 },
      bosses = { { "Titanosaur", 1, 0.0837, 0.4047 }, { "Cinder", 1, 0.139, 0.6295 }, { "Vitrix", 1, 0.5106, 0.3006 }, { "Izha'Rel and Tor'Rel", 1, 0.6456, 0.3872 }, { "Direhorn Matriarch", 1, 0.8462, 0.6028 }, { "Thunderhoof", 1, 0.6287, 0.7361 }, { "Bolt", 1, 0.4265, 0.7025 }, { "Venomridge", 1, 0.3736, 0.6249 }, { "Snowtalon", 1, 0.1075, 0.1409 }, { "Nanaya", 1, 0.7343, 0.5905 } },
      turnins = {  } },
  },
  ["Stratholme"] = {
    { wing = "Living", floors = { { floor = 1, map = 317, tiles = "Interface\\WorldMap\\Stratholme\\Stratholme1_" } }, entrance = { 1, 0.6753, 0.8779 },
      bosses = { { "Skul", 1, 0.5746, 0.6525 }, { "Hearthsinger Forresten", 1, 0.6058, 0.3277 }, { "The Unforgiven", 1, 0.7347, 0.2045 }, { "Timmy the Cruel", 1, 0.3866, 0.3594 }, { "Ezra Grimm", 1, 0.5582, 0.6843 }, { "Malor the Zealous", 1, 0.2976, 0.4088 }, { "Crimson Hammersmith", 1, 0.127, 0.4834 }, { "Cannon Master Willey", 1, 0.0427, 0.5106 }, { "Archivist Galford", 1, 0.273, 0.7501 }, { "Balnazzar", 1, 0.2043, 0.8189 } },
      turnins = {  } },
    { wing = "Undead", floors = { { floor = 1, map = 318, tiles = "Interface\\WorldMap\\Stratholme\\Stratholme2_" } }, entrance = { 1, 0.6586, 0.9025 },
      bosses = { { "Magistrate Barthilas", 1, 0.5664, 0.1615 }, { "Stonespine", 1, 0.6498, 0.4896 }, { "Nerub'enkan", 1, 0.5728, 0.4617 }, { "Baroness Anastari", 1, 0.7456, 0.4692 }, { "Maleki the Pallid", 1, 0.6743, 0.2278 }, { "Ramstein the Gorger", 1, 0.4561, 0.1983 }, { "Baron Rivendare", 1, 0.3723, 0.1992 } },
      turnins = {  } },
  },
  ["Sunken Temple"] = {
    { wing = "", floors = { { floor = 1, map = nil, tiles = "Interface\\WorldMap\\TheTempleOfAtalHakkar\\TheTempleOfAtalHakkar1_" } }, entrance = { 1, 0.4996, 0.1303 },
      bosses = { { "Atal'alarion", 1, 0.4995, 0.4555 }, { "Avatar of Hakkar", 1, 0.2409, 0.4531 }, { "Jammal'an the Prophet", 1, 0.761, 0.4544 }, { "Ogom the Wretched", 1, 0.7904, 0.3955 }, { "Dreamscythe & Weaver", 1, 0.5009, 0.3832 }, { "Morphaz & Hazzas", 1, 0.4987, 0.8659 }, { "Shade of Eranikus", 1, 0.6669, 0.8734 } },
      turnins = {  } },
  },
  ["The Deadmines"] = {
    { wing = "", floors = { { floor = 1, map = 291, tiles = "Interface\\WorldMap\\TheDeadmines\\TheDeadmines1_" }, { floor = 2, map = 292, tiles = "Interface\\WorldMap\\TheDeadmines\\TheDeadmines2_" } }, entrance = { 1, 0.2955, 0.1352 },
      bosses = { { "Rhahk'Zor", 1, 0.366, 0.6102 }, { "Miner Johnson", 1, 0.5237, 0.5023 }, { "Sneed's Shredder", 1, 0.4756, 0.8656 }, { "Sneed", 1, 0.5357, 0.8659 }, { "Gilnid", 2, 0.1223, 0.7558 }, { "Mr. Smite", 2, 0.516, 0.1708 }, { "Captain Greenskin", 2, 0.5752, 0.3505 }, { "Edwin VanCleef", 2, 0.606, 0.4528 }, { "Cookie", 2, 0.6658, 0.4305 } },
      turnins = {  } },
  },
  ["The Drowned City"] = {
    { wing = "", floors = { { floor = 1, image = "DrownedCityMap", right = 1.0, bottom = 0.668, label = "The Drowned City" }, { floor = 2, image = "DrownedCityAtalByzalMap", right = 1.0, bottom = 0.668, label = "Atal'Byzal" } }, entrance = { 1, 0.8465, 0.5214 },
      bosses = { { "Zul'Alai", 1, 0.6978, 0.5726 }, { "Primeval Elemental", 2, 0.6677, 0.5503 }, { "Umbra", 1, 0.5457, 0.8298 }, { "Pyromancer Braxton", 1, 0.496, 0.3686 }, { "Var'Taka", 1, 0.5148, 0.6897 }, { "Captain Dreadrise", 1, 0.5461, 0.3441 }, { "Deathless Marrow", 1, 0.3494, 0.5367 }, { "Min'loth the Serpent", 1, 0.197, 0.5395 }, { "Gill", 1, 0.4465, 0.5134 } },
      turnins = {  } },
  },
  ["The Stockade"] = {
    { wing = "", floors = { { floor = 1, map = 225, tiles = "Interface\\WorldMap\\TheStockade\\TheStockade1_" } }, entrance = { 1, 0.5005, 0.8158 },
      bosses = { { "Targorr the Dread", 1, 0.4404, 0.4457 }, { "Kam Deepfury", 1, 0.6922, 0.2884 }, { "Hamhock", 1, 0.7806, 0.4576 }, { "Bazil Thredd", 1, 0.8641, 0.5272 }, { "Dextren Ward", 1, 0.2159, 0.262 }, { "Bruegal Ironknuckle", 1, 0.2918, 0.4441 } },
      turnins = {  } },
  },
  ["Uldaman"] = {
    { wing = "", floors = { { floor = 1, map = 230, tiles = "Interface\\WorldMap\\Uldaman\\Uldaman1_" }, { floor = 2, map = 231, tiles = "Interface\\WorldMap\\Uldaman\\Uldaman2_" } }, entrance = { 1, 0.6793, 0.725 },
      bosses = { { "The Lost Dwarves", 1, 0.5841, 0.9202 }, { "Revelosh", 1, 0.5341, 0.7257 }, { "Ironaya", 1, 0.3722, 0.7393 }, { "Obsidian Sentinel", 1, 0.2871, 0.6017 }, { "Ancient Stone Keeper", 1, 0.4753, 0.4401 }, { "Galgann Firehammer", 1, 0.2677, 0.3277 }, { "Grimlok", 1, 0.2195, 0.257 }, { "Archaedas", 2, 0.5534, 0.5042 } },
      turnins = {  } },
  },
  ["Wailing Caverns"] = {
    { wing = "", floors = { { floor = 1, map = 279, tiles = "Interface\\WorldMap\\WailingCaverns\\WailingCaverns1_" } }, entrance = { 1, 0.4659, 0.5901 },
      bosses = { { "Lady Anacondra", 1, 0.3106, 0.4302 }, { "Kresh", 1, 0.3856, 0.3505 }, { "Lord Cobrahn", 1, 0.1556, 0.571 }, { "Lord Pythas", 1, 0.8569, 0.2891 }, { "Skum", 1, 0.9278, 0.7929 }, { "Deviate Faerie Dragon", 1, 0.5803, 0.6008 }, { "Lord Serpentis", 1, 0.6158, 0.5354 }, { "Verdan the Everliving", 1, 0.5455, 0.4601 }, { "Mutanus the Devourer", 1, 0.3455, 0.131 } },
      turnins = {  } },
  },
  ["Zul'Farrak"] = {
    { wing = "", floors = { { floor = 1, map = nil, tiles = "Interface\\WorldMap\\ZulFarrak\\ZulFarrak" } }, entrance = { 1, 0.5526, 0.88 },
      bosses = { { "Antu'sul", 1, 0.6462, 0.2764 }, { "Witch Doctor Zum'rah", 1, 0.4426, 0.1761 }, { "Shadowpriest Sezz'ziz", 1, 0.2968, 0.1742 }, { "Sergeant Bly", 1, 0.3102, 0.1603 }, { "Theka the Martyr", 1, 0.5284, 0.2695 }, { "Hydromancer Velratha", 1, 0.2892, 0.3663 }, { "Gahz'rilla", 1, 0.3122, 0.4147 }, { "Zerillis", 1, 0.5489, 0.4012 }, { "Sandarr Dunereaver", 1, 0.5244, 0.4286 }, { "Chief Ukorz Sandscalp", 1, 0.4222, 0.3299 }, { "Ruuzlu", 1, 0.4234, 0.3297 } },
      turnins = {  } },
  },
}
