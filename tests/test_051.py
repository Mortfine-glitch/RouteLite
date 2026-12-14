"""0.51: the optional full 1-60 guide. Settings > Guide & route > Guide: start routes (default) / full 1-60 guide / off.
Full: the start route, then the Alliance 12-60 guide converted from vanilla-1-60-guidelime (MIT)."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
run("""function UnitFactionGroup() return 'Alliance' end; function UnitRace() return 'Human', 'Human', 1 end
function UnitClass() return 'Warrior', 'WARRIOR', 1 end
LEVEL = 5; UnitLevel = function() return LEVEL end""")
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("RL.DataSideReset(); RouteLiteDB.route = 'ALLIANCE_ELWYNN'")
start_n = lua("#RL.RouteSteps()")
ok("the default is the start routes", lua("RL.GuideMode()") == "start" and start_n < 12, start_n)
ok("the full guide data is loaded (Alliance)", lua("#RL.FULLGUIDE.ALLIANCE.steps") > 400, lua("#RL.FULLGUIDE.ALLIANCE.steps"))
run("RL.GuideModeSet('full')")
ok("full: the start route, then the 12-60 guide, then the zone picker", lua("#RL.RouteSteps()") == start_n + lua("#RL.FULLGUIDE.ALLIANCE.steps"))
ok("   at level 5 it starts at step 1", lua("RouteLiteDB.step") == 1)
run("LEVEL = 25; RL.GuideModeSet('full')")
st = lua("RL.RouteSteps()[RouteLiteDB.step].txt")
ok("   at level 25 it starts at the zone visit for your level", lua("(function() local s = RL.RouteSteps()[RouteLiteDB.step]; return s.band ~= nil and 25 < s.band[2] end)()") is True, st)
ok("   that step has a waypoint", lua("(function() local s = RL.RouteSteps()[RouteLiteDB.step]; return s.map ~= nil and s.x ~= nil end)()") is True)
ok("   the guide window shows it", st.split(":")[0] in clean(RL_text := lua("RL.GuideText()")), RL_text[:80])
# a step moves on with its quest
idx = lua("(function() for i, s in ipairs(RL.RouteSteps()) do if s.accept == 'Plagued Lands' then return i end end end)()")
run("function UnitFactionGroup() return 'Alliance' end; LEVEL = 13; RL.GuideModeSet('full'); RouteLiteDB.step = %d" % idx)
run("C_QuestLog.GetTitleForQuestID = function(id) if id == 2118 then return 'Plagued Lands' end end")
fire("QUEST_ACCEPTED", 2118)
ok("accepting the step's quest moves the guide on (Plagued Lands)", lua("RouteLiteDB.step") == idx + 1, lua("RouteLiteDB.step"))
run("RL.GuideModeSet('off')")
ok("off: only the zone picker", lua("#RL.RouteSteps()") <= 2 and lua("RL.RouteSteps()[1].pick") is True)
run("RL.GuideModeSet('start')")
ok("start again: the start route", lua("#RL.RouteSteps()") == start_n)
run("function UnitFactionGroup() return 'Horde' end; RouteLiteDB.route = 'HORDE_DUROTAR'; RL.GuideModeSet('full')")
ok("Horde: no full guide yet, the start route stays", lua("RL.RouteSteps()[1].band") is None and lua("RL.FullGuideForMe()") is None)
labels = lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Guide & route')) do o[#o+1] = l.label or '' end return table.concat(o, '|') end)()")
ok("the choice is in Settings", "Guide" in labels.split("|"), labels[:200])
ok("licence and credits are shipped", os.path.isfile(os.path.join(ADDON, "Data", "Guidelime1-60-LICENSE.txt"))
   and "vanilla-1-60-guidelime" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())
ok("FullGuide.lua is ASCII", all(ord(c) < 128 for c in open(os.path.join(ADDON, "Data", "FullGuide.lua")).read()))
# 0.51: map markers, one per spawn area
areas = lua("(function() local a = RL.SpotAreas({ {10,10}, {12,11}, {11,13}, {70,70}, {72,71}, {40,80} }); return #a .. ':' .. a[1].n .. ':' .. math.floor(a[1][1]) end)()")
ok("spawn points are grouped into areas, biggest first (3 areas)", areas.startswith("3:3:") or areas.startswith("3:3"), areas)
run("""RouteLiteDB.mapPinsEach = false
RL.QuestSpots = function(id, map) return { slay = { pts = { {10,10} }, areas = { {11,11,n=3}, {71,70,n=2}, {40,80,n=1} }, label = 'Bloodpetal Lasher' } } end
RL.TrackerQuests = function() return { { id = 4141, title = 'Larion and Muigin', level = 52, objectives = {} } } end""")
n = lua("(function() local n = 0 for _, d in ipairs(RL.QuestMapPins(1449)) do if d.kind == 'obj' then n = n + 1 end end return n end)()")
ok("the world map gets one marker per area (3)", n == 3, n)
import sys
sys.exit(summary())
