"""0.43.9: RouteLite's own dungeon map window (game map tiles; entrance, bosses, quest NPCs from Dungeon Journal by
Exehn, used with permission), one label per dungeon on a map (Dire Maul's four doors), bigger icons, icons drawn
after the map's first opening (it has no size yet), /rlite dmap check."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Orc', 'Orc', 2 end
function UnitClass() return 'Warrior', 'WARRIOR', 1 end; RL.DataSideReset()
LEVEL = 20; UnitLevel = function() return LEVEL end; MAPNOW = 1436
C_Map.GetBestMapForUnit = function() return MAPNOW end
CANVAS = CreateFrame('Frame'); CANVAS._w = 0; CANVAS._h = 0
CANVAS.GetEffectiveScale = function() return 1 end; UIParent.GetEffectiveScale = function() return 1 end
WorldMapFrame = CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame.GetCanvas = function() return CANVAS end
WMAP = 1413; WorldMapFrame.GetMapID = function() return WMAP end; WorldMapFrame:Show()
function cat(n) for _, d in ipairs(RL.DungeonCatalog) do if d.name == n then return d end end end""")

print("=== 1. FIRST OPENING OF THE MAP ===")
run("RL.DungeonPinsRefresh()")
ok("map not laid out yet: nothing drawn", lua("(function() for _, p in ipairs(RL.DungeonPinFrames()) do if p:IsShown() then return false end end return true end)()") is True)
run("CANVAS._w = 1000; CANVAS._h = 667; RL.DungeonPinsRefresh()")
n = lua("(function() local n = 0 for _, p in ipairs(RL.DungeonPinFrames()) do if p:IsShown() then n = n + 1 end end return n end)()")
ok("   once it has a size, the next check draws the 3 Barrens portals (it used to wait for another map)", n == 3, n)
qm = open(os.path.join(ADDON, "QuestMap.lua")).read(); gr = open(os.path.join(ADDON, "Grind.lua")).read()
ok("   same fix for the quest icons and the grind squares", "keyVals.n = nil; return end" in qm and "keyVals.n = nil; return end" in gr)
run("PRINTS = {}; RL.Print = function(s) PRINTS[#PRINTS + 1] = s end; RL.DungeonMapCommand('check')")
t = " / ".join(clean(lua("PRINTS[%d]" % i)) for i in range(1, lua("#PRINTS") + 1))
ok("/rlite dmap check: map, setting, entrances and icons drawn", "map 1413" in t and "setting on" in t and "entrances on this map: 3" in t and "icons drawn: 3" in t, t)

print()
print("=== 2. DIRE MAUL: ONE LABEL ===")
run("WMAP = 1444; RL.DungeonPinsRefresh(true); F = RL.DungeonPinFrames()")
labels = lua("(function() local n, s = 0, 0 for _, p in ipairs(F) do if p:IsShown() then s = s + 1; if p.label:IsShown() then n = n + 1 end end end return n .. '/' .. s end)()")
ok("Feralas: 4 Dire Maul doors, one label", labels == "1/4", labels)
ok("   icons 28 on screen", lua("F[1]._w") == 28)
run("TIP = nil; for _, p in ipairs(F) do if p:IsShown() and p.data.otherDoor then TIP = RL.DungeonEntranceTip({ p.data.dungeons[1], map = 1444, x = 1, y = 1, otherDoor = true }) end end")
ok("   the other doors' tooltip: 'Another door of it'", lua("(function() for _, l in ipairs(TIP or {}) do if l.text == 'Another door of it' then return true end end return false end)()") is True)
run("WMAP = 1413")

print()
print("=== 3. DUNGEON MAP DATA ===")
ok("Data/DungeonMaps.lua: 28 dungeons", lua("(function() local n = 0 for _ in pairs(RL.DATA.DMAPS) do n = n + 1 end return n end)()") == 28)
ok("credited to Dungeon Journal by Exehn", "Exehn" in open(os.path.join(ADDON, "Data", "DungeonMaps.lua")).read() and "Exehn" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())
ok("only the game's own map tiles (no images from another addon)", "Interface\\\\AddOns" not in open(os.path.join(ADDON, "Data", "DungeonMaps.lua")).read())
run("PG = RL.DungeonMapPages(cat('Scarlet Monastery'))")
labs = [lua("PG[%d].label" % i) for i in range(1, lua("#PG") + 1)]
ok("Scarlet Monastery: one tab per wing", sorted(labs) == ["Armory", "Cathedral", "Graveyard", "Library"], labs)
run("PG = RL.DungeonMapPages(cat('Blackfathom Deeps'))")
ok("Blackfathom Deeps: one tab per floor", lua("#PG") == 3 and lua("PG[2].label") == "Floor 2", [lua("PG[%d].label" % i) for i in range(1, lua("#PG") + 1)])
run("TL = RL.DungeonMapTiles(RL.DungeonMapPages(cat('The Deadmines'))[1])")
ok("The Deadmines: the game's 12 map tiles, 4 x 3", lua("#TL") == 12 and "Interface\\WorldMap\\" in lua("TL[1].file") and lua("TL[12].file").endswith("12"))
ok("   laid out on the 600 x 400 map", abs(lua("TL[2].x") - 600 * 256 / 1002) < 0.01 and abs(lua("TL[5].y") - 600 * 256 / 1002) < 0.01)

print()
print("=== 4. THE WINDOW ===")
run("""LOG = { { isHeader = true, title = 'The Deadmines' }, { title = 'The Defias Brotherhood', questID = 166, level = 22 } }
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function() return false end
C_QuestLog.GetQuestObjectives = function() return { { text = 'Edwin VanCleef slain: 0/1', finished = false } } end
local lib = RL.Lib(); local obj = lib.Quest.objectives; lib.Quest.objectives = function(id) if id == 166 then return { { { 639 } } } end return obj(id) end
RL.DungeonMapOpen(cat('The Deadmines')); W = RL.DungeonMapWindow()""")
ok("opens on The Deadmines", lua("W:IsShown() and W.dungeon == cat('The Deadmines')") is True)
ok("   12 tiles drawn", lua("(function() local n = 0 for _, t in ipairs(W.tiles) do if t:IsShown() then n = n + 1 end end return n end)()") == 12)
run("MK = RL.DungeonMapMarks(cat('The Deadmines'), RL.DungeonMapPages(cat('The Deadmines'))[1]); MK2 = RL.DungeonMapMarks(cat('The Deadmines'), RL.DungeonMapPages(cat('The Deadmines'))[2])")
kinds = lua("(function() local t = {} for _, m in ipairs(MK) do t[#t+1] = m.kind end return table.concat(t, ',') end)()")
ok("   marks: the entrance and the bosses", kinds.startswith("entrance,boss"), kinds)
ok("   floor 2: VanCleef, number 8, marked as needed", lua("(function() local v for _, m in ipairs(MK2) do if m.name == 'Edwin VanCleef' then v = m end end return v and v.need and v.n end)()") == 8)
ok("   floor 1 has no VanCleef", lua("(function() for _, m in ipairs(MK) do if m.name == 'Edwin VanCleef' then return false end end return true end)()") is True)
shown = lua("(function() local n = 0 for _, m in ipairs(W.marks) do if m:IsShown() then n = n + 1 end end return n end)()")
ok("   drawn on the map", shown == lua("#MK"), (shown, lua("#MK")))
side = [clean(W) for W in [lua("RouteLiteDungeonMap.side[%d]:GetText()" % i) or "" for i in range(1, 27)]]
ok("beside it: title, your quest and its objective", side[0].startswith("The Deadmines  17-26") and "The Defias Brotherhood" in side and any("Edwin VanCleef slain: 0/1" in x for x in side), side[:8])
ok("   the bosses in order", any(x.startswith("1. ") for x in side) and any("Edwin VanCleef" in x and x[0].isdigit() for x in side))
ok("   two floors: two tabs", lua("(function() local n = 0 for _, t in ipairs(W.tabs) do if t:IsShown() then n = n + 1 end end return n end)()") == 2)
run("RL.DungeonMapOpen(cat('Scarlet Monastery'))")
ok("Scarlet Monastery: 4 tabs", lua("(function() local n = 0 for _, t in ipairs(W.tabs) do if t:IsShown() then n = n + 1 end end return n end)()") == 4)
run("W.tabs[2]:GetScript('OnClick')(W.tabs[2])")
ok("   a tab switches the page", lua("W.page") == 2)
run("RL.DungeonMapOpen(cat('Hall of Thanes'))")
ok("Hall of Thanes (no game art): Dungeon Journal's picture since 0.47, bosses listed",
   lua("W.map.none:IsShown()") is False and "Media\\DJ\\HallOfThanesMap" in (lua("W.tiles[1]._tex") or "") and any("Faldrim Anvilmar" in clean(lua("RouteLiteDungeonMap.side[%d]:GetText()" % i) or "") for i in range(1, 27)))
run("W:Hide()")
summary()
