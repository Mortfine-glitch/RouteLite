"""0.42: quests already in your log count for their zone. Before, a zone only counted the quests you could still pick up,
so the Hinterlands said "little left for you (0 quests)" while a Hinterlands quest sat in the log."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""LEVEL = 49; UnitLevel = function() return LEVEL end; MAPNOW = 1425
C_Map.GetBestMapForUnit = function() return MAPNOW end
RL.AvailIndexReady = function() return true end
RL.AvailGather = function() return {} end
-- the log: one Hinterlands quest (filed under its zone), one Feralas quest whose objective spot is in Feralas,
-- one complete quest whose turn-in is in Tanaris
LOG = {
  { isHeader = true, title = 'The Hinterlands' },
  { title = 'Hunt the Savages', questID = 9001, level = 48 },
  { isHeader = true, title = 'Undercity' },
  { title = 'Faraway Errand', questID = 9002, level = 47 },
  { title = 'Done Deal', questID = 9003, level = 46 },
}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function(id) return id == 9003 end
RL.QuestSpots = function(id, map) if id == 9002 and map == 1444 then return { slay = { pts = { { 50, 50 } } } } end return {} end
RL.QuestTurnIn = function(id, map) if id == 9003 and map == 1446 then return { pts = { { 50, 50 } } } end return nil end
RL.QuestXPRaw = function(id) return 4000 end
RL.LogZonesReset(); RL.ZoneStatsReset()""")

print("=== LOG QUESTS BY ZONE ===")
ok("the Hinterlands quest counts for the Hinterlands", lua("RL.LogInZone(1425) and RL.LogInZone(1425).n") == 1)
ok("an objective spot puts a quest in its zone (Feralas)", lua("RL.LogInZone(1444) and RL.LogInZone(1444).n") == 1)
ok("a complete quest counts where it is turned in (Tanaris)", lua("RL.LogInZone(1446) and RL.LogInZone(1446).n") == 1)
ok("a zone with nothing of the log has nothing", lua("RL.LogInZone(1427)") is None)
ok("   the XP of those quests is kept", lua("RL.LogInZone(1425).xp") == 4000)
run("ST = RL.ZoneStats(1425)")
ok("ZoneStats: 0 to pick up, 1 in the log", lua("ST.n") == 0 and lua("ST.log") == 1, (lua("ST.n"), lua("ST.log")))
ok("   and the zone's XP includes it", lua("ST.simXp") > 0)

print()
print("=== TEXTS ===")
t = clean(lua("RL.PickText()"))
ok("the guide no longer says 0 quests left", "0 quests" not in t and "1 quest in your log, 0 to pick up" in t, t)
run("TQ = RL.TrackerQuests()")
ok("the tracker reads the log zones", lua("TQ[1].zone") == "The Hinterlands")
run("SL = RL.TrackerSummaryLines(RL.TrackerQuests())")
zt = clean(lua("(function() local o = {}; for _, l in ipairs(SL) do o[#o + 1] = l.text end; return table.concat(o, ' / ') end)()"))
ok("Zone tab: 'in your log', not 'nothing left'", "1 in your log, nothing new to pick up" in zt and "nothing left here" not in zt, zt)

print()
print("=== WHERE DO YOU WANT TO QUEST? ===")
run("PL = RL.ZonePickerLines()")
allt = clean(lua("(function() local o = {}; for _, l in ipairs(PL) do o[#o + 1] = l.text .. '  ' .. (l.right or '') end; return table.concat(o, ' / ') end)()"))
ok("a 'Quests in your log' section", "Quests in your log" in allt, allt[:400])
ok("   it lists the Hinterlands, Feralas and Tanaris", all(n in allt for n in ("The Hinterlands", "Feralas", "Tanaris")))
ok("   with the count", "1 in log" in allt)
ok("zone lines get an '(N in log)' tag", "(1 in log)" in allt, allt)
run("RL.ZonesToggle()")
ok("the window opens with it", lua("RouteLiteZones:IsShown()"))

print()
print("=== NO LOG ===")
run("LOG = {}; RL.LogZonesReset(); RL.ZoneStatsReset(); ST = RL.ZoneStats(1425)")
ok("an empty log adds nothing", lua("ST.log") == 0 and lua("next(RL.LogZones())") is None)
ok("   and the old text comes back", "0 quests" in clean(lua("RL.PickText()")))
summary()
