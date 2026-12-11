"""0.43.4: quest data from QuestieDB 1.1.13, quest-giver preview on NPC tooltips, hide low-level quests, map tooltips
that group overlapping icons and show objective progress, icons the same size on screen, zone box on the world map."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Tauren', 'Tauren', 6 end
function UnitClass() return 'Hunter', 'HUNTER', 3 end; RL.DataSideReset()
LEVEL = 12; UnitLevel = function() return LEVEL end; MAPNOW = 1412
C_Map.GetBestMapForUnit = function() return MAPNOW end""")

print("=== 1. QUEST DATA 1.1.13 ===")
ok("built from QuestieDB 1.1.13", "QuestieDB 1.1.13" in open(os.path.join(ADDON, "Data", "Quests.lua")).readline())
ok("Devourer of Souls (1472) now has its level, 20", lua("RL.OwnLib.Quest.questLevel(1472)") == 20)
ok("the credits say 1.1.13", "QuestieDB 1.1.13" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())

print()
print("=== 2. LOW-LEVEL QUESTS ===")
ok("default: hide grey", lua("RL.LowQuestMode()") == "grey" and lua("RL.LowQuestLabel()") == "hide grey")
ok("a level 5 quest is grey at 12: hidden", lua("RL.QuestTooLow({ lvl = 5, qlvl = 5 }, 12)") is True)
ok("a level 9 quest is green at 12: kept", lua("RL.QuestTooLow({ lvl = 9, qlvl = 9 }, 12)") is False)
run("RL.LowQuestCycle()")
ok("next: hide grey and green", lua("RL.LowQuestMode()") == "green" and lua("RL.QuestTooLow({ lvl = 9, qlvl = 9 }, 12)") is True)
run("RL.LowQuestCycle()")
ok("then show all", lua("RL.LowQuestMode()") == "show" and lua("RL.QuestTooLow({ lvl = 5, qlvl = 5 }, 12)") is False)
run("RL.LowQuestCycle()")
run("RL.OnQuestieReady(); RL.AvailBuildIndex = RL.AvailBuildIndex")
run("LEVEL = 30; A = RL.AvailGather('now', true, 1412)")
ok("Quests here in Mulgore at 30: no grey quest left", lua("(function() for _, it in ipairs(A) do if RL.QuestIsGrey(RL.QuestLevelOf(it.e), 30) then return false end end return true end)()"))
run("RouteLiteDB.lowQuests = 'show'; B = RL.AvailGather('now', true, 1412); RouteLiteDB.lowQuests = nil")
ok("   'show all' brings them back", lua("#B") > lua("#A"), (lua("#A"), lua("#B")))
run("LEVEL = 12")

print()
print("=== 3. QUEST-GIVER PREVIEW ===")
ok("on by default (Helpers)", lua("RL.HelperOn('giver')") is True)
# a Mulgore quest giver at level 12: find one with a quest doable now
run("""GIVER = nil
for _, it in ipairs(RL.AvailGather('now', true, 1412)) do
  if it.e.givers and it.e.givers[1] then GIVER = it.e.givers[1]; GQ = it.e.id; break end
end""")
ok("a Mulgore quest giver is found", lua("GIVER") is not None)
run("G = RL.QuestsFromGiver(GIVER)")
ok("   RL.QuestsFromGiver lists its quest", lua("(function() for _, e in ipairs(G.now) do if e.id == GQ then return true end end return false end)()"))
run("GL = RL.QuestGiverLines(GIVER, false)")
t = [clean(lua("GL[%d].text" % i)) for i in range(1, lua("#GL") + 1)]
ok("   tooltip line: '! [level] name'", any(x.startswith("! [") for x in t), t)
run("""TT = {}; TIP = { AddLine = function(_, s) TT[#TT + 1] = s end, AddDoubleLine = function(_, a, b) TT[#TT + 1] = a .. ' | ' .. (b or '') end, Show = function() end }
UnitGUID = function() return 'Creature-0-1-2-3-' .. GIVER .. '-0000ABCD' end
RL.QuestGiverTip(TIP, 'mouseover')""")
ok("hovering the NPC adds the preview", lua("#TT") >= 1 and clean(lua("TT[1]")).startswith("! ["), lua("TT[1]"))
run("""LOG = { { isHeader = true, title = 'Mulgore' }, { title = 'Some Quest', questID = 9500, level = 10 } }
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function(id) return id == 9500 end
local fb = RL.OwnLib.Quest.finishedBy; RL.OwnLib.Quest.finishedBy = function(id) if id == 9500 then return { { GIVER } } end return fb(id) end
GL = RL.QuestGiverLines(GIVER, false)""")
ok("a log quest you turn in to them: '? ... (ready)' first", clean(lua("GL[1].text")) == "? Some Quest  (ready)", lua("GL[1].text"))
run("TT = {}; RL.HelperSet('giver', false); RL.QuestGiverTip(TIP, 'mouseover'); RL.HelperSet('giver', true)")
ok("turned off: nothing", lua("#TT") == 0)
run("UnitGUID = function() return 'Creature-0-1-2-3-999999-0000ABCD' end; TT = {}; RL.QuestGiverTip(TIP, 'mouseover')")
ok("an NPC that gives nothing: nothing", lua("#TT") == 0)
ok("the tooltip hook calls it", open(os.path.join(ADDON, "QuestTips.lua")).read().count("pcall(RL.QuestGiverTip") == 2)

print()
print("=== 4. MAP TOOLTIPS AND ICON SIZE ===")
run("""CANVAS = CreateFrame('Frame'); CANVAS._w = 1000; CANVAS._h = 667
CANVAS.GetEffectiveScale = function() return CSCALE end; CSCALE = 0.5
UIParent.GetEffectiveScale = function() return 1 end
SC = CreateFrame('Frame'); SC._w = 800; SC._h = 534
WorldMapFrame = CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame.GetCanvas = function() return CANVAS end
WorldMapFrame.ScrollContainer = SC
WMAP = 1412; WorldMapFrame.GetMapID = function() return WMAP end; WorldMapFrame:Show()
LOG = { { isHeader = true, title = 'Mulgore' }, { title = 'Kill Things', questID = 9501, level = 12 } }
C_QuestLog.IsComplete = function() return false end
C_QuestLog.GetQuestObjectives = function(id) return { { type = 'monster', text = 'Bristleback slain: 4/10', finished = false } } end
RL.QuestSpots = function(id, map) if id == 9501 and map == 1412 then return { slay = { pts = { { 50, 50 }, { 50.2, 50.1 } }, label = 'Bristleback' } } end return {} end
RL.QuestMapRefresh(true)""")
run("OBJ = nil; for _, p in ipairs(RL.QuestMapPinFrames()) do if p:IsShown() and p.data.kind == 'obj' then OBJ = p; break end end")
ok("objective icons are drawn with their kind's icon", lua("OBJ ~= nil") and "INV_Sword" in (lua("OBJ.tex._tex") or ""), lua("OBJ and OBJ.tex._tex"))
ok("   size on screen kept: 18 x 0.75 / scale 0.5 = 27 map units", abs(lua("OBJ._w") - 27) < 0.01, lua("OBJ._w"))
run("TT = {}; GameTooltip = GameTooltip or CreateFrame('Frame', 'GameTooltip'); GameTooltip.SetOwner = function() TT = {} end; GameTooltip.SetText = function(_, t) TT[#TT + 1] = t end; GameTooltip.AddLine = function(_, t) TT[#TT + 1] = t end; GameTooltip.Show = function() end")
run("OBJ._s.OnEnter(OBJ)")
tt = [clean(x) for x in lua("TT").values()]
ok("hovering an objective: the quest, the mob and the progress", tt[0] == "[12] Kill Things" and "Kill: Bristleback" in tt[1] and "Bristleback slain: 4/10" in tt[2], tt)
ok("   two icons on the same spot give one block", sum(1 for x in tt if x.startswith("[12] Kill Things")) == 1)
run("CSCALE = 1; RL.QuestMapRefresh()")
ok("zooming in (scale 1): the icon shrinks in map units, same on screen", abs(lua("OBJ._w") - 13.5) < 0.01, lua("OBJ._w"))

print()
print("=== 5. ZONE BOX ===")
ok("on by default", lua("RL.MapBoxOn()") is True)
run("MAPNOW = 1412; LEVEL = 12; RL.MapBoxRefresh(true); BOX = RL.MapBox()")
ok("on Mulgore's map: the box shows Mulgore", lua("BOX:IsShown()") and clean(lua("BOX.lines[1]._text")).startswith("Mulgore"), lua("BOX.lines[1]._text"))
ok("   anchored to the visible map, not the map image", lua("BOX._parent == SC") and lua("BOX._pt[1]") == "TOPLEFT")
ok("   'you are here', and no Travel button", "you are here" in clean(lua("BOX.lines[1]._text")) and not lua("BOX.go:IsShown()"))
run("""WMAP = 1414; C_Map.GetMapInfo = function(m) if m == 1414 then return { mapID = 1414, mapType = 2 } end end
SC.GetNormalizedCursorPosition = function() return 0.5, 0.5 end
C_Map.GetMapInfoAtPosition = function(m, x, y) return { mapID = 1413 } end
RL.MapBoxRefresh(true)""")
ok("on Kalimdor: the zone under the mouse (The Barrens)", lua("BOX:IsShown()") and clean(lua("BOX.lines[1]._text")).startswith("The Barrens"), lua("BOX.lines[1]._text"))
ok("   with a Travel here button", lua("BOX.go:IsShown()"))
run("DEST = nil; local sd = RL.SetDestination; RL.SetDestination = function(z) DEST = z end; BOX.go._s.OnClick(BOX.go); RL.SetDestination = sd")
ok("   which plans the trip there", lua("DEST and DEST.map") == 1413)
run("C_Map.GetMapInfoAtPosition = function() return nil end; BOX.IsMouseOver = function() return false end; RL.MapBoxRefresh(true)")
ok("over the sea: no box", not lua("BOX:IsShown()"))
run("C_Map.GetMapInfoAtPosition = function() return { mapID = 1413 } end; RL.MapBoxRefresh(true); BOX.fold._s.OnClick(BOX.fold)")
ok("clicking the title folds it to one line", lua("BOX.lines[2]._text") == "" and "(+)" in clean(lua("BOX.lines[1]._text")))
run("BOX.fold._s.OnClick(BOX.fold); RL.MapBoxToggle()")
ok("turned off in Settings: hidden", not lua("BOX:IsShown()"))
run("RL.MapBoxToggle(); ST = RL.SettingsOpen('world map')")
lab = [clean(l) for l in lua("(function() local t = {} for _, l in ipairs(RouteLiteSettings.lines) do t[#t + 1] = l.label or '' end return t end)()").values()]
ok("Settings > World map: 'Zone box on the world map'", "Zone box on the world map" in lab, lab)
run("RL.SettingsOpen('quest list')")
lab = [clean(l) for l in lua("(function() local t = {} for _, l in ipairs(RouteLiteSettings.lines) do t[#t + 1] = l.label or '' end return t end)()").values()]
ok("Settings > Quest list: 'Low-level quests'", "Low-level quests" in lab, lab)
run("RL.SettingsOpen('helpers')")
lab = [clean(l) for l in lua("(function() local t = {} for _, l in ipairs(RouteLiteSettings.lines) do t[#t + 1] = l.label or '' end return t end)()").values()]
ok("Settings > Helpers: 'Quest preview on quest givers'", "Quest preview on quest givers" in lab, lab)
summary()
