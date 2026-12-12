"""0.43.8: dungeon entrances on the world map (portal icon, name, levels; tooltip, click, Shift-click; continent
map), the game's own dungeon maps (Map button, /rlite dmap, opening on the dungeon you are in) and the dungeon box
(your quests, bosses, the ones your quests need)."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Orc', 'Orc', 2 end
function UnitClass() return 'Warrior', 'WARRIOR', 1 end; RL.DataSideReset()
LEVEL = 30; UnitLevel = function() return LEVEL end; MAPNOW = 1413
C_Map.GetBestMapForUnit = function() return MAPNOW end
INFO = { [1413] = { name = 'The Barrens', mapType = 3 }, [1414] = { name = 'Kalimdor', mapType = 2 },
  [291] = { name = 'The Deadmines', mapType = 4 }, [292] = { name = 'The Deadmines', mapType = 4 },
  [279] = { name = 'Wailing Caverns', mapType = 4 } }
C_Map.GetMapInfo = function(id) local i = INFO[id]; if i then return { name = i.name, mapType = i.mapType, mapID = id } end end
C_Map.GetMapGroupID = function(id) if id == 291 or id == 292 then return 7 end end
C_Map.GetMapRectOnMap = function(m, on) if m == 1413 and on == 1414 then return 0.4, 0.6, 0.3, 0.7 end end
CANVAS = CreateFrame('Frame'); CANVAS._w = 1000; CANVAS._h = 667
CANVAS.GetEffectiveScale = function() return 1 end; UIParent.GetEffectiveScale = function() return 1 end
SC = CreateFrame('Frame'); SC._w = 800; SC._h = 534
WorldMapFrame = CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame.GetCanvas = function() return CANVAS end
WorldMapFrame.ScrollContainer = SC
WMAP = 1413; WorldMapFrame.GetMapID = function() return WMAP end; WorldMapFrame.SetMapID = function(self, id) WMAP = id end
WorldMapFrame:Show()
function cat(n) for _, d in ipairs(RL.DungeonCatalog) do if d.name == n then return d end end end""")

print("=== 1. ENTRANCES ===")
ok("Wailing Caverns: one entrance, The Barrens 46, 36.5", lua("(function() local e = RL.DungeonEntrances(cat('Wailing Caverns')); return #e == 1 and e[1].map == 1413 and e[1].x == 46 and e[1].y == 36.5 end)()") is True)
ok("Stratholme: its two doors (close duplicates dropped)", lua("#RL.DungeonEntrances(cat('Stratholme'))") == 2, lua("#RL.DungeonEntrances(cat('Stratholme'))"))
ok("Uldaman: two entrances", lua("#RL.DungeonEntrances(cat('Uldaman'))") == 2)
ok("new Forever dungeons too: The Drowned City, Hall of Thanes, Krol'dok Stronghold",
   lua("#RL.DungeonEntrances(cat('The Drowned City')) > 0 and #RL.DungeonEntrances(cat('Hall of Thanes')) > 0 and #RL.DungeonEntrances(cat(\"Krol'dok Stronghold\")) > 0") is True)
ok("Sunken Temple found under its database name", lua("#RL.DungeonEntrances(cat('Sunken Temple'))") == 1)
run("P = RL.DungeonPinsFor(1413)")
names = sorted(lua("(function() local t = {} for _, p in ipairs(P) do for _, d in ipairs(p.dungeons) do t[#t+1] = d.name end end return table.concat(t, ',') end)()").split(","))
ok("The Barrens: Wailing Caverns, Razorfen Kraul, Razorfen Downs", names == ["Razorfen Downs", "Razorfen Kraul", "Wailing Caverns"], names)
run("P = RL.DungeonPinsFor(1428)")
ok("Burning Steppes: Blackrock Depths and Spire share one door (one icon, both names)",
   lua("(function() for _, p in ipairs(P) do if #p.dungeons == 2 then return true end end return false end)()") is True)
ok("   label: both names with their levels", "Blackrock Depths" in clean(lua("(function() for _, p in ipairs(P) do if #p.dungeons == 2 then return RL.DungeonPinLabel(p) end end end)()") or "") and "52-60" in (lua("(function() for _, p in ipairs(P) do if #p.dungeons == 2 then return RL.DungeonPinLabel(p) end end end)()") or ""))
run("P = RL.DungeonPinsFor(1453)")
ok("Horde: no Stockade icon in Stormwind", lua("#P") == 0)

print()
print("=== 2. ON THE MAP ===")
run("RL.DungeonPinsRefresh(true); F = RL.DungeonPinFrames()")
shown = lua("(function() local n = 0 for _, p in ipairs(F) do if p:IsShown() then n = n + 1 end end return n end)()")
ok("3 portal icons on The Barrens", shown == 3, shown)
run("WC = nil; for _, p in ipairs(F) do if p:IsShown() and p.data.dungeons[1].name == 'Wailing Caverns' then WC = p end end")
ok("   placed at 46%, 36.5% of the map", lua("WC._pt and math.abs(WC._pt[4] - 460) < 0.01 and math.abs(WC._pt[5] + 243.455) < 0.01") is True, lua("WC._pt and (WC._pt[4] .. ',' .. WC._pt[5])"))
ok("   label 'Wailing Caverns' + gold '15-24'", clean(lua("WC.label:GetText()")) == "Wailing Caverns\n15-24", lua("WC.label:GetText()"))
ok("   28 on screen (0.43.9: was 22)", lua("WC._w") == 28)
run("TIP = RL.DungeonEntranceTip({ cat('Razorfen Kraul'), map = 1413, x = 42.9, y = 90.2 })")
t = [clean(lua("TIP[%d].text" % i)) for i in range(1, lua("#TIP") + 1)]
ok("tooltip: name, levels and 'right for you' at 30", t[0] == "Razorfen Kraul" and "levels 29-38" in t[1] and "right for you" in t[1], t)
ok("   entrance and the two clicks", any("Entrance: " in x and "42.9, 90.2" in x for x in t) and "Click: arrow to the entrance" in t and any("Shift-click" in x for x in t), t)
run("GOTO = nil; RL.GoToPoint = function(m, x, y, l) GOTO = { m, x, y, l } end; WC:GetScript('OnClick')(WC)")
ok("click: the arrow to the entrance", lua("GOTO and GOTO[1] == 1413 and GOTO[2] == 46 and GOTO[4] == 'Entrance: Wailing Caverns'") is True)
run("DC = nil; local dc = RL.DungeonsCommand; RL.DungeonsCommand = function(a) DC = a end; RL.DungeonPinClick(WC.data, true); RL.DungeonsCommand = dc")
ok("Shift-click: the dungeon's page", lua("DC") == "Wailing Caverns")
run("WMAP = 1414; RL.DungeonPinsRefresh(true)")
ok("continent map: icons without text, smaller", lua("(function() for _, p in ipairs(F) do if p:IsShown() and p.data.dungeons[1].name == 'Wailing Caverns' then return p._w == 16 and not p.label:IsShown() end end return false end)()") is True)
ok("   placed through the zone's rectangle on the continent", lua("(function() for _, p in ipairs(F) do if p:IsShown() and p.data.dungeons[1].name == 'Wailing Caverns' then return math.abs(p.data.x - 49.2) < 0.01 and math.abs(p.data.y - 44.6) < 0.01 end end end)()") is True)
run("RL.DungeonPinsToggle()")
ok("setting off: no icons", lua("(function() for _, p in ipairs(F) do if p:IsShown() then return false end end return true end)()") is True)
run("RL.DungeonPinsToggle(); WMAP = 1413")

print()
print("=== 3. DUNGEON MAPS (0.43.9: RouteLite's own window, see test_0439) ===")
run("C_Map.GetMapArtLayers = function(id) if INFO[id] and INFO[id].mapType == 4 then return { { tileWidth = 256, tileHeight = 256, layerWidth = 1002, layerHeight = 668 } } end end")
ok("The Deadmines' map found by name and art (first floor)", lua("RL.DungeonMapID(cat('The Deadmines'))") == 291)
ok("a floor of it belongs to it", lua("RL.DungeonForMap(292) == cat('The Deadmines')") is True)
ok("no map in the game: nil", lua("RL.DungeonMapID(cat('Blackmaw Hold'))") is None)
run("RL.DungeonMapOpen(cat('The Deadmines'))")
ok("Map button / dmap: the dungeon map window opens on it", lua("RL.DungeonMapWindow():IsShown() and RL.DungeonMapWindow().dungeon == cat('The Deadmines')") is True)
run("RL.DungeonMapWindow():Hide(); RL.CurrentDungeon = function() return cat('Wailing Caverns') end; RL.DungeonMapOnShow()")
ok("inside Wailing Caverns, opening the world map draws it over the map (0.47.5: no extra window)", lua("RL.DungeonOverlayShown() and RL.DungeonOverlay().dungeon == cat('Wailing Caverns') and not RL.DungeonMapWindow():IsShown()") is True)
run("RL.DungeonMapWindow():Hide(); RouteLiteDB.dungeonMode = false; RL.DungeonMapOnShow(); RouteLiteDB.dungeonMode = nil; RL.CurrentDungeon = function() return nil end")
ok("   not with dungeon mode off", lua("RL.DungeonMapWindow():IsShown() or RL.DungeonOverlayShown()") is False)
run("RL.DungeonMapCommand('deadm')")
ok("/rlite dmap deadm", lua("RL.DungeonMapWindow().dungeon == cat('The Deadmines')") is True)
run("RL.DungeonMapWindow():Hide()")

print()
print("=== 4. DUNGEON BOX ===")
b = lua("(function() local t = {} for _, x in ipairs(RL.DungeonBosses(cat('The Deadmines'))) do t[#t+1] = x.name end return table.concat(t, ',') end)()")
ok("Deadmines bosses in order, VanCleef last", b.startswith("Rhahk'Zor,Sneed") and b.endswith("Edwin VanCleef"), b)
run("""LOG = { { isHeader = true, title = 'The Deadmines' }, { title = 'The Defias Brotherhood', questID = 166, level = 22 } }
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function() return false end
C_QuestLog.GetQuestObjectives = function() return { { text = 'Edwin VanCleef slain: 0/1', finished = false } } end
local lib = RL.Lib(); local obj = lib.Quest.objectives; lib.Quest.objectives = function(id) if id == 166 then return { { { 639 } } } end return obj(id) end
WMAP = 291; Z, HOW = RL.MapBoxZone(WorldMapFrame); L = RL.ZoneBoxLines(Z)""")
ok("on the Deadmines map the box is the dungeon box", lua("HOW") == "dungeon" and lua("Z.dungeon == cat('The Deadmines')") is True)
lines = [clean(lua("L[%d].text" % i)) for i in range(1, lua("#L") + 1)]
ok("   title with levels", lines[0].startswith("The Deadmines  17-26"), lines[0])
ok("   your quest with its objective", any("The Defias Brotherhood" in x and "Edwin VanCleef slain: 0/1" in x for x in lines), lines)
ok("   bosses listed, VanCleef marked as needed", any("Edwin VanCleef*" in x for x in lines) and any("needed by a quest" in x for x in lines), lines)
run("RL.MapBoxRefresh(true); BOX = RL.MapBox()")
ok("   no 'Travel here' button on a dungeon map", lua("BOX.go:IsShown()") is False)
run("WMAP = 1413")

print()
print("=== 5. WIRING ===")
core = open(os.path.join(ADDON, "Core.lua")).read()
toc = open(os.path.join(ADDON, "RouteLite.toc")).read()
ok("Settings > Guide: Dungeon entrances on the map", "Dungeon entrances on the map" in core)
ok("/rlite dmap", 'cmd == "dmap"' in core)
ok("DungeonMap.lua and Data/Bosses.lua in the .toc", "DungeonMap.lua" in toc and "Data\\Bosses.lua" in toc)
ok("the Dungeons window has a 'Dungeon map' button", "Dungeon map" in open(os.path.join(ADDON, "Dungeons.lua")).read())
ok("credits name Bosses.lua", "Bosses.lua" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())
summary()
