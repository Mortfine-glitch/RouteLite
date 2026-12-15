import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
# le meme audit, mais apres avoir change l'etat de chaque fenetre
extra = {
 "guide replie": "RL.GuideCollapse(true)",
 "liste onglet 'All'": "RL.AvailCommand('all'); RL.AvailRefresh()",
 "liste zone entiere + soon": "RL.AvailCommand('scope zone'); RL.AvailCommand('soon'); RL.AvailRefresh()",
 "suivi onglet Route": "RL.TrackerShow('route')",
 "suivi onglet Tracker": "RL.TrackerShow('tracker')",
 "suivi onglet Zone": "RL.TrackerShow('zone')",
 "suivi plein de longues quetes": "GetZoneText = function() return 'The Hinterlands' end; MAPNOW = 1425; "
   "LOG = { { isHeader = true, title = 'The Hinterlands' }, "
   "{ questID = 101, title = 'Message to the Wildhammer and a much longer title', level = 48 }, "
   "{ questID = 102, title = 'Rescue OOX-09/HL!', level = 48 }, "
   "{ isHeader = true, title = 'Stranglethorn Vale and its very long header name' }, "
   "{ questID = 201, title = 'The Green Hills of Stranglethorn: Chapter IV', level = 40 } }; "
   "C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end; "
   "C_QuestLog.GetQuestObjectives = function(id) return { { type = 'event', text = 'Escort OOX-09/HL to the shoreline beyond Overlook Cliff and keep it alive', finished = false } } end; "
   "RL.TrackerShow('tracker')",
 "nettoyage du journal ouvert": "GetZoneText = function() return 'The Hinterlands' end; MAPNOW = 1425; LEVEL = 48; "
   "LOG = { { isHeader = true, title = 'Stranglethorn Vale' }, "
   "{ questID = 301, title = 'The Green Hills of Stranglethorn: Chapter IV and more', level = 40 }, "
   "{ questID = 302, title = 'A Grey Quest With A Rather Long Name Indeed', level = 20 } }; "
   "C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end; "
   "RouteLiteDB.cleanupOpen = true; RL.TrackerShow('route'); "
   "RL.ConfirmAbandon({ id = 301, title = 'The Green Hills of Stranglethorn: Chapter IV and more' })",
 "fantome": "UnitIsGhost = function() return true end; "
   "C_DeathInfo = { GetCorpseMapPosition = function() return { GetXY = function() return 0.3, 0.7 end } end }; RL.ArrowRetarget()",
 "en vol": "TAXI = { { 'Revantusk Village, The Hinterlands', 'CURRENT' }, { 'Light\\'s Hope Chapel, Eastern Plaguelands', 'REACHABLE' } }; "
   "UnitOnTaxi = function() return true end; RL.FlightTakeoff(2); RL.FlightTick(); RL.ArrowRetarget()",
 "route riche (optionnel, still to do)": "LEVEL = 5; RL.routes.T = { name = 'Test route', steps = { "
   "{ txt = 'Set your hearthstone at the inn of the village and keep it there', stay = 'X', accept = 'A' }, "
   "{ txt = 'Camping', optional = true }, { txt = 'X step', id = 'X' } } }; "
   "SlashCmdList.ROUTELITE('route T'); SlashCmdList.ROUTELITE('goto 2'); RL.GuideCollapse(false)",
 "calculatrice avec historique": "RouteLiteCalc.edit:SetText('123456789*987654321+(1/3)'); RouteLiteCalc.keys['=']._s.OnClick(RouteLiteCalc.keys['=']); "
   "RouteLiteCalc.edit:SetText('1/0'); RouteLiteCalc.keys['=']._s.OnClick(RouteLiteCalc.keys['='])",
 "suivi trie, ligne allumee, repose": "GetXPExhaustion = function() return 123456 end; GetZoneText = function() return 'Thunder Bluff' end; "
   "LOG = { { isHeader = true, title = 'Thunder Bluff' }, { questID = 1, title = 'A quest that moved on just now', level = 35 } }; "
   "OBJN = 1; C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end; "
   "C_QuestLog.GetQuestObjectives = function() return { { type = 'monster', text = OBJN .. '/10 Plainstriders slain near the river', finished = false } } end; "
   "RL.TrackerShow('tracker'); OBJN = 2; RL.TrackerRefresh()",
 "suivi qui defile": "LOG = { { isHeader = true, title = 'Thunder Bluff' } }; for i = 1, 30 do LOG[#LOG + 1] = { questID = 500 + i, title = 'Quest number ' .. i, level = 35 } end; "
   "C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end; RL.TrackerShow('tracker')",
 "trajet annule": "RL.CancelDestination(); RL.Refresh(); RL.TrackerShow('route')",
 "guide replie, sans trajet": "RL.CancelDestination(); RL.GuideCollapse(true)",
 "donjons 'All related'": "if RL.DungeonQuestModeToggle then RL.DungeonQuestModeToggle() end",
 "lieux: categorie auberge": "if RL.PlacesCommand then RL.PlacesCommand('innkeeper') end",
 "0.29 onglets: Guide": "RL.TabsToggle(true); RL.BlockTabSet('guide')",
 "0.29 onglets: Tracker": "RL.TabsToggle(true); RL.BlockTabSet('tracker')",
 "0.29 onglets: Here": "RL.TabsToggle(true); RL.BlockTabSet('here')",
 "0.29 ligne des vols": "NumTaxiNodes = function() return 0 end; TaxiNodeGetType = function() return 'NONE' end; RouteLiteDB.flights = nil; RL.Refresh()",
 "0.29 sections du suivi": "LOG = { { isHeader = true, title = 'Thunder Bluff' }, { questID = 1, title = 'Alpha', level = 35 }, { questID = 5, title = 'Old One', level = 20 }, { isHeader = true, title = 'The Barrens' }, { questID = 3, title = 'Charlie', level = 34 } }; "
   "C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end; RL.TrackerShow('tracker')",
 "0.30 liste des skins, skin Magma": "RL.SkinSet('magma'); RL.SkinPickerToggle()",
 "0.33 zones, Alliance niveau 20": "function UnitFactionGroup() return 'Alliance' end; function UnitRace() return 'Human', 'Human', 1 end; LEVEL = 20; MAPNOW = 1429; RL.CancelDestination(); RL.ZoneStatsReset(); if not RouteLiteZones or not RouteLiteZones:IsShown() then RL.ZonesToggle() end; RL.ZonesRefresh()",
 "0.33 zones, Alliance niveau 30": "function UnitFactionGroup() return 'Alliance' end; function UnitRace() return 'Dwarf', 'Dwarf', 3 end; LEVEL = 30; MAPNOW = 1437; RL.ZoneStatsReset(); RL.ZonesRefresh(); RL.DungeonsRefresh()",
 "0.33 skin Alliance, bleu vif": "function UnitFactionGroup() return 'Alliance' end; RL.ThemeCommand('auto'); RL.ThemeRetint(); RL.SkinPickerToggle()",
 "reglages inverses": "RL.ArrowToggle(); RL.XPToggle(); RL.RouteToggle(); RL.DifficultyCycle(); RL.BlizzTrackerToggle(); RL.DungeonModeToggle()",
 "0.36 farm: session pleine": "time = function() return 1000000 end; RL.FarmStart(); local s = RL.FarmDB().s; s.cash = 123456789; s.quest = 98765432; s.items = 987654321; s.mobs = 12345; s.count = 54321; "
   "for q = 0, 4 do s.byQ[q] = 123456789 end; s.zone = 'Blackrock Depths and a long zone name'; "
   "s.loot[1] = { n = 999, v = 987654321, name = 'Thunderfury, Blessed Blade of the Windseeker', q = 4, src = 'ah' }; "
   "for i = 1, 5 do RL.FarmEnterInstance('Dungeon ' .. i) end; RL.FarmRefresh()",
 "0.36 farm: sans Auctionator, vendeur": "RL.FarmSetPrices('vendor'); RL.FarmRefresh()",
 "0.37 entrainement integre + maitre d'armes": "RL.DATA = RL.DATA or {}; RL.DATA.SPELLS = { PRIEST = { {1243,1,10}, {2052,4,100,{2050}}, {2053,10,300,{2052}}, {15430,30,5300,{15237},nil,15237} } }; "
   "function UnitClass() return 'Priest', 'PRIEST', 5 end; LEVEL = 12; IsSpellKnown = function(id) return id == 198 end; "
   "GetSpellInfo = function(id) return ({ [1243] = 'Power Word: Fortitude', [1180] = 'Daggers', [227] = 'Staves' })[id] end; RL.TrainRefresh()",
 "0.37 maitre d'armes Alliance": "RL.DATA = RL.DATA or {}; RL.DATA.SPELLS = { WARRIOR = { {6673,1,10} } }; "
   "function UnitClass() return 'Warrior', 'WARRIOR', 1 end; function UnitFactionGroup() return 'Alliance' end; LEVEL = 12; RL.TrainRefresh()",
 "0.37.7 demoniste: grimoires": "local f = io.open(ADDON_DIR .. '/Data/Spells.lua'); if f then local src = f:read('*a'); f:close(); loadstring(src)('RouteLite', RL) end; "
   "function UnitClass() return 'Warlock', 'WARLOCK', 9 end; LEVEL = 30; RL.TrainRefresh(); RouteLiteTrain._s.OnMouseWheel(RouteLiteTrain, -20)",
 "0.37.7 mage: teleports": "local f = io.open(ADDON_DIR .. '/Data/Spells.lua'); if f then local src = f:read('*a'); f:close(); loadstring(src)('RouteLite', RL) end; "
   "function UnitClass() return 'Mage', 'MAGE', 8 end; LEVEL = 40; GetSpellInfo = function(id) if id == 3566 then return 'Teleport: Thunder Bluff and a long name' end return 'Spell ' .. id end; RL.TrainRefresh(); RouteLiteTrain._s.OnMouseWheel(RouteLiteTrain, -30)",
 "0.43 reglages: xp bar": "RL.SettingsOpen('xp bar')",
 "0.43.6 reglages: look + chat": "RL.SettingsOpen('look')",
 "0.45 reglages: look (cartes de skins)": "RL.SettingsOpen('look')",
 "0.45 reglages: world map + grind": "RouteLiteDB.grindMap = true; RL.SettingsOpen('world map')",
 "0.45 reglages: quests": "RL.SettingsOpen('quests')",
 "0.45 reglages: recherche": "RL.SettingsOpen(); RouteLiteSettingsSearch:SetText('map'); RouteLiteSettingsSearch._s.OnTextChanged(RouteLiteSettingsSearch)",
 "0.47 farm planner (mageweave goal)": "LEVEL = 49; MAPNOW = 1425; RL.GoldWantCommand('mageweave 30')",
 "0.47 farm window + planner button": "RL.FarmToggle()",
 "0.47 farm planner (gold)": "LEVEL = 49; MAPNOW = 1425; RL.GoldWantCommand('gold')",
 "0.47 reglages: helpers + gold farming": "RL.SettingsOpen('helpers')",
 "0.47 dungeon map zul'farrak (DJ picture)": "LEVEL = 46; for _, d in ipairs(RL.DungeonCatalog) do if d.name == \"Zul'Farrak\" then RL.DungeonMapOpen(d) end end",
 "0.46 guide forge big number": "RL.ThemeSet('forge'); RouteLiteDB.step = 3; RL.Refresh()",
 "0.46 guide goblin work order": "RL.ThemeSet('goblin'); RouteLiteDB.step = 3; RL.Refresh(); RL.TrackerShow('tracker')",
 "0.46 guide kaldorei moons": "RL.ThemeSet('kaldorei'); RouteLiteDB.step = 2; RL.Refresh()",
 "0.46 guide arcane timeline": "RL.ThemeSet('arcane'); RouteLiteDB.step = 2; RL.Refresh(); RL.TrackerShow('tracker')",
 "0.46 xp bar pixel": "UnitXP = function() return 4000 end; RL.ThemeSet('pixel'); RouteLiteDB.skinXPBar = true; RL.SkinXPBarRefresh()",
 "0.45 skin pixel": "RL.ThemeSet('pixel'); RL.SettingsOpen('look')",
 "0.45 skin goblin": "RL.ThemeSet('goblin'); RL.TrackerShow('tracker')",
 "0.45 skin ghost": "RL.ThemeSet('ghost')",
 "0.44.0 reglages: advanced + memory": "GetAddOnMemoryUsage = function() return 41234 end; UpdateAddOnMemoryUsage = function() end; RL.SettingsOpen('advanced')",
 "0.43.9 dungeon map window": "LEVEL = 40; for _, d in ipairs(RL.DungeonCatalog) do if d.name == 'Scarlet Monastery' then RL.DungeonMapOpen(d) end end",
 "0.43.9 dungeon map window brd": "LEVEL = 55; for _, d in ipairs(RL.DungeonCatalog) do if d.name == 'Blackrock Depths' then RL.DungeonMapOpen(d) end end",
 "0.43.8 dungeons: detail + map button": "LEVEL = 20; RL.DungeonsCommand('deadmines')",
 "0.43 reglages: guide + grind": "RouteLiteDB.grindMap = true; RL.SettingsOpen('guide')",
 "0.43 grind spots": "LEVEL = 49; MAPNOW = 1425; RL.GrindCommand()",
 "0.42 zones avec quetes du journal": "GetZoneText = function() return 'The Hinterlands' end; MAPNOW = 1425; LEVEL = 49; RL.CancelDestination(); "
   "LOG = { { isHeader = true, title = 'The Hinterlands' }, { questID = 101, title = 'Hunt the Savages', level = 48 }, "
   "{ isHeader = true, title = 'Stranglethorn Vale' }, { questID = 201, title = 'The Green Hills of Stranglethorn', level = 40 } }; "
   "C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end; "
   "RL.LogZonesReset(); RL.ZoneStatsReset(); if not RouteLiteZones or not RouteLiteZones:IsShown() then RL.ZonesToggle() end; RL.ZonesRefresh(); RL.TrackerShow('zone')",
 "0.38 or des quetes (zones)": "local f = io.open(ADDON_DIR .. '/Data/Money.lua'); if f then local src = f:read('*a'); f:close(); loadstring(src)('RouteLite', RL) end; RouteLiteDB.questMoney = { [7] = 1234567 }; RL.AvailIndexReady = function() return true end; RL.AvailGather = function() local t = {} for i = 1, 38 do t[i] = { e = { id = (i == 1) and 7 or (i + 10), lvl = 20, x = 50, y = 50 } } end return t end; LEVEL = 20; RL.ZoneStatsReset(); if not RouteLiteZones or not RouteLiteZones:IsShown() then RL.ZonesToggle() end; RL.ZonesRefresh()",
 "0.38.1 XP des mobs (zones)": "for _, n in ipairs({ 'Money.lua', 'Kills.lua' }) do local f = io.open(ADDON_DIR .. '/Data/' .. n); if f then local src = f:read('*a'); f:close(); loadstring(src)('RouteLite', RL) end end; RL.AvailIndexReady = function() return true end; local ids = {} for id in pairs(RL.DATA.KILLS) do ids[#ids + 1] = id; if #ids >= 60 then break end end; RL.AvailGather = function() local t = {} for i, id in ipairs(ids) do t[i] = { e = { id = id, lvl = 12, x = 50, y = 50 } } end return t end; LEVEL = 12; RL.ZoneStatsReset(); if not RouteLiteZones or not RouteLiteZones:IsShown() then RL.ZonesToggle() end; RL.ZonesRefresh()",
 "0.39 fenetre Helpers": "RL.HelpersOpen()",
 "0.39 alerte rare": "RL.RaresForget(); RL.RareAlert({ name = 'Foreman Rigger the Very Long Named Rare of Stonetalon', kind = 'rare', level = 24, elite = true, map = 1442, x = 40, y = 50 })",
 "0.39 quete chronometree": "LOG = { { isHeader = true, title = 'The Barrens' }, { questID = 100, title = 'A timed delivery with a long title for the tracker', level = 20 } }; C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end; C_QuestLog.GetTimeAllowed = function() return 7200, 10 end; RL.TrackerShow('tracker'); RL.TrackerRefresh()",
 "0.40 fenetre Market": "time = function() return 86400 * 20000 end; for i = 1, 12 do RL.MarketRecord(1000 + i, 'Thunderfury, Blessed Blade of the Windseeker ' .. i, 5, 1000 * i, 5, 86400 * 19995); RL.MarketRecord(1000 + i, nil, nil, 9876543 * i, 50) end; RouteLiteMarketDB.realms[RL.MarketRealmKey()].lastFull = 86400 * 19999; RL.MarketOpen()",
 "0.40 boite a copier (export)": "time = function() return 86400 * 20000 end; RL.MarketRecord(2770, 'Copper Ore', 1, 90, 20); RL.MarketExport()",
 "0.40 fenetre Professions": "SK = { {'Professions', true}, {'Leatherworking', false, 224, 225}, {'Engineering', false, 300, 300}, {'Secondary Skills', true}, {'First Aid', false, 1, 75} }; function GetNumSkillLines() return #SK end; function GetSkillLineInfo(i) local s = SK[i]; return s[1], s[2], true, s[3], 0, 0, s[4] end; RL.ProfessionsOpen(); RL.ProfOpenGuide('leatherworking')",
 "0.41 onglet RouteLite (hotel des ventes)": "time = function() return 86400 * 20000 end; AuctionHouseFrame = CreateFrame('Frame', 'AuctionHouseFrame'); AuctionHouseFrame:SetSize(800, 640); C_AuctionHouse = { ReplicateItems = function() end, SendBrowseQuery = function() end }; for i = 1, 12 do RL.MarketRecord(1000 + i, 'Thunderfury, Blessed Blade of the Windseeker ' .. i, 5, 1000 * i, 5, 86400 * 19995); RL.MarketRecord(1000 + i, nil, nil, 9876543 * i, 50) end; RouteLiteMarketDB.lastAsk = 86400 * 20000 - 60; RL.MarketCatScan(); RL.MarketTabSetup(); RL.MarketTabSelect(); RL.MarketViewRefresh()",
 "0.41 fenetre graphiques": "time = function() return 86400 * 20000 end; for i = 1, 40 do for d = 6, 0, -1 do RL.MarketRecord(1000 + i, 'Thunderfury, Blessed Blade of the Windseeker ' .. i, 5, 9876543 * i + d * 1234567, 500 + d, 86400 * (20000 - d)) end end; RL.MarketChartOpen(1007)",
 "0.41 reglages: guide": "LEVEL = 5; RL.SettingsOpen('guide')",
 "0.41 reglages: helpers": "RL.SettingsOpen('helpers')",
 "0.41 reglages: market": "RL.SettingsOpen('market')",
 "0.41 reglages: tracker": "RL.SettingsOpen('quest tracker')",
 "0.47.5 carte de donjon sur la carte du monde": "SC = CreateFrame('Frame'); SC._w = 800; SC._h = 534; WorldMapFrame = CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame.ScrollContainer = SC; WorldMapFrame:Show(); RL.CurrentDungeon = function() for _, d in ipairs(RL.DungeonCatalog) do if d.name == 'Wailing Caverns' then return d end end end; RL.DungeonMapOnShow()",
 "0.47.3 barre a tirer (reglages)": "S = RL.SettingsOpen('helpers'); local b = S.scrollBar; if b and b.shown then b.hit._top = 500; CURSOR_Y = 500 - b.h / 2; b.hit._s.OnMouseDown(b.hit, 'LeftButton'); CURSOR_Y = 500 - b.trackH; b.hit._s.OnUpdate(b.hit, 0.02); b.hit._s.OnMouseUp(b.hit, 'LeftButton') end",
 "0.47.9 route depuis le journal (onglet Route)": "MAPNOW = 1425; LEVEL = 49; RL.CancelDestination(); LOG = { { isHeader = true, title = 'The Hinterlands' }, { questID = 101, title = 'Hunt the Savages', level = 48 }, { isHeader = true, title = 'Stranglethorn Vale' }, { questID = 201, title = 'The Green Hills of Stranglethorn', level = 40 } }; C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end; RL.LogZonesReset(); RL.LogTourReset(); RouteLiteDB.logRoute = true; RL.TrackerShow('route'); RL.TrackerRefresh()",
 "0.47.9 reglages: quetes cachees": "RouteLiteDB.hiddenQuests = { [101] = { how = 'giver', npc = 'Belgrom Rockmaul' }, [201] = { how = 'hand' } }; RL.SettingsOpen('quests')",
 "0.48.0 icones feu de camp et sac de couchage": "RL.CampCommand('test')",
 "0.51.1 fenetre Forever items (marche)": "for id, _ in pairs(RL.DATA.FGEAR.items) do RL.MarketRecord(id, nil, nil, 123456, 3) end; RL.ForeverMarketOpen()",
 "0.51.1 fenetre Forever crafts": "RL.ProfessionsKnown = function() return { { key = 'blacksmithing', name = 'Blacksmithing', rank = 300, max = 300, kind = 'craft' } } end; RL.ForeverCraftOpen()",
 "0.53 graphique table": "NOW = 86400 * 20000 + 3600; time = function() return NOW end; for d = 6, 0, -1 do RL.MarketRecord(2770, 'Copper Ore', 1, 100 + d * 10, 50 + d, NOW - d * 86400) end; RouteLiteDB.chartStyle = nil; RouteLiteDB.chartAvg = true; RL.MarketChartOpen(); for _, v in ipairs(RL.MarketViewsForTest()) do v.sel = 2770; RL.MarketViewDraw(v) end",
 "0.53 graphique line": "NOW = 86400 * 20000 + 3600; time = function() return NOW end; for d = 6, 0, -1 do RL.MarketRecord(2770, 'Copper Ore', 1, 100 + d * 10, 50 + d, NOW - d * 86400) end; RouteLiteDB.chartStyle = 'line'; RouteLiteDB.chartAvg = true; RL.MarketChartOpen(); for _, v in ipairs(RL.MarketViewsForTest()) do v.sel = 2770; RL.MarketViewDraw(v) end",
 "0.53 graphique range": "NOW = 86400 * 20000 + 3600; time = function() return NOW end; for d = 6, 0, -1 do RL.MarketRecord(2770, 'Copper Ore', 1, 100 + d * 10, 50 + d, NOW - d * 86400) end; RouteLiteDB.chartStyle = 'range'; RouteLiteDB.chartAvg = true; RL.MarketChartOpen(); for _, v in ipairs(RL.MarketViewsForTest()) do v.sel = 2770; RL.MarketViewDraw(v) end",
 "0.53 graphique candle": "NOW = 86400 * 20000 + 3600; time = function() return NOW end; for d = 6, 0, -1 do RL.MarketRecord(2770, 'Copper Ore', 1, 100 + d * 10, 50 + d, NOW - d * 86400) end; RouteLiteDB.chartStyle = 'candle'; RouteLiteDB.chartAvg = true; RL.MarketChartOpen(); for _, v in ipairs(RL.MarketViewsForTest()) do v.sel = 2770; RL.MarketViewDraw(v) end",
 "0.53 graphique ticker": "NOW = 86400 * 20000 + 3600; time = function() return NOW end; for d = 6, 0, -1 do RL.MarketRecord(2770, 'Copper Ore', 1, 100 + d * 10, 50 + d, NOW - d * 86400) end; RouteLiteDB.chartStyle = 'ticker'; RouteLiteDB.chartAvg = true; RL.MarketChartOpen(); for _, v in ipairs(RL.MarketViewsForTest()) do v.sel = 2770; RL.MarketViewDraw(v) end",
 "0.53 reglages: market (graphique, reset)": "RL.SettingsOpen('market')",
 "0.55 hero book: couverture": "RouteLiteDB.herobook = nil; RL.HeroBookToggle()",
 "0.55 hero book: nouveau heros": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('new')",
 "0.55 hero book: page avec jet": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('new'); RL.HB.NewHero('Brenna-Longname', 'rogue'); local h = RL.HB.Hero(); h.page = 'square'; RL.HB.rand = function(n) return n == 20 and 4 or 1 end; RL.HB.Choose(h, 3); RL.HB.SetView('page')",
 "0.55 hero book: page longue": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('new'); RL.HB.NewHero('Brenna', 'wizard'); local h = RL.HB.Hero(); h.bag.torch = 1; h.bag.key = 1; RL.HB.Enter(h, 'fl1'); RL.HB.SetView('page')",
 "0.55 hero book: combat": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('new'); RL.HB.NewHero('Brenna', 'wizard'); local h = RL.HB.Hero(); RL.HB.GainXP(h, 900); RL.HB.FightStart(h, { 'zombie', 'zombie' }, 'deep_won'); RL.HB.rand = function(n) return n == 20 and 2 or 1 end; for i = 1, 3 do RL.HB.FightAct(h, 'firebolt') end; RL.HB.SetView('fight')",
 "0.55 hero book: sac": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('new'); RL.HB.NewHero('Brenna', 'rogue'); local h = RL.HB.Hero(); h.bag.torch = 1; h.bag.oil = 2; h.bag.key = 1; h.bag.journal = 1; h.bag.map = 1; RL.HB.SetView('sheet')",
 "0.56 hero book: etagere": "RouteLiteDB.herobook = nil; RL.HB.NewHero('Brenna-Longname', 'rogue'); RL.HeroBookCommand('shelf')",
 "0.56 hero book: precedemment (heros)": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('shelf'); local h = RL.HB.NewHero('Brenna-Longname', 'rogue'); h.flags.ash = true; h.flags.brass = true; h.bag.key = 1; h.bag.journal = 1; h.bag.oil = 2; h.bag.torch = 1; RL.HB.GainXP(h, 900); RL.HB.Enter(h, 'end_keeper'); RL.HB.SetPrevious('aurenth', false); RL.HB.SetView('previously')",
 "0.56 hero book: precedemment (pret)": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('shelf'); RL.HB.SetPrevious('aurenth', true, 'wizard'); RL.HB.SetView('previously')",
 "0.56 hero book: niveau 4": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('shelf'); local h = RL.HB.ReadyHero('fighter', 'aurenth', 'Brenna-Longname'); RL.HB.GainXP(h, 9000); RL.HB.SetAsiPick('split'); RL.HB.SetView('levelup')",
 "0.56 hero book: heros": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('shelf'); for i = 1, 11 do local h = RL.HB.NewHero('Hero-Number-' .. i, ({'rogue','wizard','fighter'})[i % 3 + 1]); if i % 4 == 0 then RL.HB.Enter(h, 'end_drowned') end end; RL.HB.SetView('heroes')",
 "0.56 hero book: journal": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('shelf'); local h = RL.HB.ReadyHero('rogue', 'aurenth', 'Brenna-Longname'); RL.HB.SetView('log')",
 "0.56 hero book: livre II page longue": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('shelf'); local h = RL.HB.ReadyHero('wizard', 'aurenth', 'Brenna'); h.flags.f_brass_broke = true; h.flags.f_brass = nil; RL.HB.Enter(h, 'cf_wren'); RL.HB.SetView('page')",
 "0.56 hero book: combat niveau 5": "RouteLiteDB.herobook = nil; RL.HeroBookCommand('shelf'); local h = RL.HB.ReadyHero('wizard', 'aurenth', 'Brenna'); RL.HB.GainXP(h, 9000); RL.HB.ChooseAsi(h, 'main'); RL.HB.FightStart(h, { 'warden' }, 'cr_won', 'crown1'); RL.HB.SetView('fight')",
 "0.56 hero book: etagere sans images": "RouteLiteDB.herobook = nil; RouteLiteDB.heroPictures = false; RL.HB.NewHero('Brenna-Longname', 'rogue'); RL.HeroBookCommand('shelf')",
 "0.56 hero book: couverture avec image": "RouteLiteDB.herobook = nil; RouteLiteDB.heroPictures = nil; RL.HeroBookCommand('shelf'); RL.HB.SetView('intro')",
 "0.56 hero book: page de chapitre avec image": "RouteLiteDB.herobook = nil; RouteLiteDB.heroPictures = nil; RL.HeroBookCommand('shelf'); local h = RL.HB.ReadyHero('rogue', 'aurenth', 'Brenna'); RL.HB.Enter(h, 'moor1'); RL.HB.SetView('page')",
 "0.56 hero book: page avec portrait": "RouteLiteDB.herobook = nil; RouteLiteDB.heroPictures = nil; RL.HeroBookCommand('shelf'); local h = RL.HB.ReadyHero('rogue', 'aurenth', 'Brenna'); h.flags.past_sun = true; RL.HB.Enter(h, 'camp_ostric'); RL.HB.SetView('page')",
 "0.56 hero book: sac avec icones": "RouteLiteDB.herobook = nil; RouteLiteDB.heroPictures = nil; RL.HeroBookCommand('shelf'); local h = RL.HB.NewHero('Brenna', 'rogue'); h.bag.torch = 1; h.bag.oil = 2; h.bag.key = 1; h.bag.journal = 1; h.bag.map = 1; RL.HB.SetView('sheet')",
 "0.57 apercu des quetes d'une zone": "RL.ZonePreview(RL.ZoneInfo(1413) or RL.ZoneInfo(1412))",
 "0.57 la suite d'une quete": "RL.QuestPreview(500)",
 "0.57 suivi: recherche": "RL.TrackerShow('tracker'); RL.TrackerSearchToggle(true); RL.TrackerSearchSet('barrens')",
 "0.57 fleche flottante: carte au survol": "local a = RL.ArrowFrame(); if a and a.card then a.card:Show() end",
 "0.57 fleche: aspect fenetre": "RL.ArrowLookSet('card')",
 "0.37.8 barre de defilement": "RL.WindowOpen('a378', 'Scroll test', function() local t = {} for i = 1, 90 do t[i] = { text = 'A long line of text number ' .. i .. ' that runs to the right edge of the window', right = '99 / 99' } end return t end); RouteLiteWina378._s.OnMouseWheel(RouteLiteWina378, -40)"
}
base = open(os.path.join(HERE, 'audit.py')).read()
fail = 0
for label, code in extra.items():
    src = base.replace('# largeur approximative', 'run("ADDON_DIR = %%r" %% ADDON)\nrun(%r)\n# largeur approximative' % code)
    # the copy sits next to harness.py so that its "from harness import *" finds it, and is removed afterwards
    fd, tmp = tempfile.mkstemp(prefix='_audit_', suffix='.py', dir=HERE)
    with os.fdopen(fd, 'w') as fh:
        fh.write(src)
    try:
        r = subprocess.run([sys.executable, tmp], capture_output=True, text=True, cwd=HERE)
    finally:
        os.remove(tmp)
    out = r.stdout.strip().splitlines()
    bad = [l for l in out if l.startswith('  [')]
    print("%-28s %s" % (label, "ok" if not bad else "%d a corriger" % len(bad)))
    for b in bad:
        print("     " + b.strip()); fail += 1
sys.exit(1 if fail else 0)
