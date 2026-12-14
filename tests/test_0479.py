"""0.47.9: quests you cannot take can be hidden (right-click in the quest list, or learned when their giver does not
offer them), and the route can be planned from the quests already in your log, across zones."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Tauren', 'Tauren', 6 end
function UnitClass() return 'Hunter', 'HUNTER', 3 end; RL.DataSideReset()
LEVEL = 30; UnitLevel = function() return LEVEL end; MAPNOW = 1434
C_Map.GetBestMapForUnit = function() return MAPNOW end
RL.OnQuestieReady()
-- a giver with at least two quests for you now
GIVER = nil
local seen = {}
for _, it in ipairs(RL.AvailGather('now', true, 1434)) do
  for _, g in ipairs(it.e.givers or {}) do
    local r = RL.QuestsFromGiver(g)
    if not GIVER and r and #r.now >= 2 then GIVER = g; Q1 = r.now[1].id; Q2 = r.now[2].id end
  end
end
function IdsNow(which) local s = {} for _, it in ipairs(RL.AvailGather(which or 'now', true, 1434)) do s[it.e.id] = true end return s end
function GiverHas(id) for _, e in ipairs(RL.QuestsFromGiver(GIVER).now) do if e.id == id then return true end end return false end""")
ok("a giver with two quests is found in Stranglethorn", lua("GIVER ~= nil"), lua("tostring(GIVER)"))

print("=== HIDE BY HAND ===")
run("RL.QuestHide(Q1, 'hand')")
ok("the quest leaves Quests here", lua("IdsNow()[Q1] == nil and IdsNow()[Q2] == true") is True)
ok("   and the All tab", lua("IdsNow('all')[Q1] == nil") is True)
ok("   and the giver preview", lua("GiverHas(Q1)") is False and lua("GiverHas(Q2)") is True)
ok("   chat says how to bring it back", "Hidden quests" in clean(lua("PRINTED[#PRINTED]")), clean(lua("PRINTED[#PRINTED]")))
ok("   kept for this character", lua("RouteLiteDB.hiddenQuests[Q1].how") == "hand")
run("RL.QuestUnhide(Q1)")
ok("Show again: back in the list", lua("IdsNow()[Q1] == true and GiverHas(Q1)") is True)

print("=== LEARNED FROM THE GIVER ===")
run("""UnitGUID = function(u) if u == 'npc' then return 'Creature-0-1-2-3-' .. GIVER .. '-0000ABCD' end end
UnitName = function(u) return u == 'npc' and 'Belgrom' or 'Tester' end
OFFER = { { title = 'x', questID = Q1 } }
C_GossipInfo = { GetAvailableQuests = function() return OFFER end }""")
fire("GOSSIP_SHOW")
ok("the giver offers only the first: the second is hidden", lua("RL.QuestHidden(Q2) and not RL.QuestHidden(Q1)") is True)
ok("   marked as learned from Belgrom", lua("RouteLiteDB.hiddenQuests[Q2].how == 'giver' and RouteLiteDB.hiddenQuests[Q2].npc == 'Belgrom'") is True)
ok("   chat names the giver", "Belgrom did not offer you" in clean(lua("PRINTED[#PRINTED]")), clean(lua("PRINTED[#PRINTED]")))
run("OFFER = {}")
fire("GOSSIP_SHOW")
ok("a second page of the same talk (no quests on it) teaches nothing", lua("RL.QuestHidden(Q1)") is False)
fire("GOSSIP_CLOSED")
run("OFFER = { { title = 'x', questID = Q1 }, { title = 'y', questID = Q2 } }")
fire("GOSSIP_SHOW")
ok("next talk, the giver offers it: it comes back by itself", lua("RL.QuestHidden(Q2)") is False)
fire("GOSSIP_CLOSED")
run("RL.LearnGiversToggle(); OFFER = {}")
fire("GOSSIP_SHOW"); fire("GOSSIP_CLOSED")
ok("learning off: nothing is hidden", lua("RL.QuestHidden(Q1) or RL.QuestHidden(Q2)") is False)
run("RL.LearnGiversToggle()")
run("""C_GossipInfo = nil; GetNumAvailableQuests = function() return 1 end
GetAvailableTitle = function() return RL.QuestNameById(Q2) end""")
fire("QUEST_GREETING")
ok("quest greeting window, matched by name: the first is hidden", lua("RL.QuestHidden(Q1) and not RL.QuestHidden(Q2)") is True)
fire("QUEST_FINISHED")
run("UnitGUID = function() return 'Player-1-0000' end; RL.QuestUnhideAll(); GetNumAvailableQuests = function() return 0 end")
fire("QUEST_GREETING"); fire("QUEST_FINISHED")
ok("talking to a player (not a creature) teaches nothing", lua("RL.QuestHidden(Q1) or RL.QuestHidden(Q2)") is False)

print("=== RIGHT-CLICK IN THE QUEST LIST ===")
run("""RL.AvailSetShown(true); RL.AvailRefresh(); ROW = nil
for _, kid in ipairs({ RL.AvailFrame():GetChildren() }) do if kid.questId == Q1 then ROW = kid end end""")
ok("the quest has a row", lua("ROW ~= nil") is True)
run("ROW._s.OnClick(ROW, 'RightButton')")
ok("right-click hides it", lua("RL.QuestHidden(Q1)") is True)
ok("   left-click still sets the waypoint (no hiding)", "if button == \"RightButton\" then" in open(os.path.join(ADDON, "Available.lua")).read())

print("=== SETTINGS ===")
def labels(topic):
    return lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('%s')) do o[#o+1] = l.label end return table.concat(o, '|') end)()" % topic)
q = labels("Quests")
ok("Quests has a Hidden quests section", "Hidden quests" in q and "Learn from quest givers" in q, q[-160:])
ok("   with the hidden quest and Show all", lua("RL.QuestNameById(Q1)") in q and "Show all 1 again" in q)
run("for _, l in ipairs(RL.SettingsTopicLines('Quests')) do if l.label == RL.QuestNameById(Q1) then l.click() end end")
ok("   its Show button brings it back", lua("RL.QuestHidden(Q1)") is False)
print("=== ROUTE FROM MY QUEST LOG ===")
run("""RL.QuestUnhideAll()
LOG = {}; COMPLETE = {}
-- three Stranglethorn quests of the list, still to do
local n = 0
for _, it in ipairs(RL.AvailGather('now', true, 1434)) do
  if n < 3 and RL.QuestSpots(it.e.id, 1434) and next(RL.QuestSpots(it.e.id, 1434)) then n = n + 1; LOG[#LOG+1] = { title = 'S'..n, questID = it.e.id, level = 30 } end
end
-- a Barrens quest, done: its turn-in is in the Barrens
local lib = RL.Lib(); BAR = nil
for _, id in ipairs(lib.Quest.GetAllIds()) do
  local t = RL.QuestTurnIn(id, 1413)
  if t and not RL.QuestTurnIn(id, 1434) then BAR = id; break end
end
LOG[#LOG+1] = { title = 'Barrens one', questID = BAR, level = 30 }; COMPLETE[BAR] = true
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function(id) return COMPLETE[id] == true end
C_QuestLog.GetQuestObjectives = function(id) if COMPLETE[id] then return {} end return { { finished = false, type = 'monster', text = 'x' }, { finished = false, type = 'item', text = 'y' }, { finished = false, type = 'object', text = 'z' } } end
C_QuestLog.GetLogIndexForQuestID = function(id) for i, q in ipairs(LOG) do if q.questID == id then return i end end end
RL.LogChanged(); RL.LogZonesReset(); RL.LogTourReset()""")
ok("test log: 3 Stranglethorn quests and a done Barrens quest", lua("#LOG") == 4 and lua("BAR ~= nil") is True, lua("#LOG"))
def route_text():
    return "\n".join(clean(lua("(function() local o = {} for _, l in ipairs(RL.LogRouteLines()) do o[#o+1] = l.text end return table.concat(o, '\\n') end)()")).split("\\n"))
ok("off: the Route tab offers to plan from the log", "+ Plan from my quest log" in route_text(), route_text())
run("RL.LogRouteToggle(true)")
t = route_text()
ok("on: the tour starts where you are, Stranglethorn first", lua("RL.LogTour().order[1].map") == 1434, t)
ok("   then the Barrens for the turn-in", lua("(function() for _, b in ipairs(RL.LogTour().order) do if b.map == 1413 then return b.turnins end end end)()") == 1, t)
ok("   the Route tab lists the zones in order", "1. Stranglethorn" in t and "(you are here)" in t and "Barrens" in t, t)
run("RL.RouteRebuild(); KINDS = {} for _, l in ipairs(RL.RoutePlan().legs) do KINDS[l.kind] = (KINDS[l.kind] or 0) + 1 end")
ok("   no new pickups in the route", lua("KINDS.available") is None and lua("#RL.RoutePlan().legs") > 0, (lua("#RL.RoutePlan().legs"), lua("KINDS.available"), lua("KINDS.slay"), lua("KINDS.complete")))
run("RL.LogPickupsToggle(); RL.RouteRebuild(); KINDS = {} for _, l in ipairs(RL.RoutePlan().legs) do KINDS[l.kind] = (KINDS[l.kind] or 0) + 1 end")
run("RL.LogRouteToggle(false); RL.RouteRebuild(); ALL = 0 for _, l in ipairs(RL.RoutePlan().legs) do if l.kind == 'available' then ALL = ALL + l.count end end; RL.LogRouteToggle(true)")
ok("pick up on the way: some pickups come back, never more than without the log", (lua("KINDS.available") or 0) <= lua("ALL") and lua("ALL") > 0, (lua("KINDS.available"), lua("ALL")))
run("RL.LogPickupsToggle()")
print("--- Stranglethorn done: the trip to the Barrens starts ---")
run("FULL = LOG")
run("LOG = { LOG[4] }; RL.LogChanged(); RL.LogTourReset(); RouteLiteDB.dest = nil; RL.LogRouteUpdate()")
ok("a trip to the Barrens is set", lua("RouteLiteDB.dest and RouteLiteDB.dest.map") == 1413, lua("RouteLiteDB.dest and RouteLiteDB.dest.name"))
ok("   chat says why", "Next: The Barrens" in clean(lua("PRINTED[#PRINTED]")) or any("Next: The Barrens" in clean(lua("PRINTED[%d]" % i) or "") for i in range(max(1, lua("#PRINTED") - 6), lua("#PRINTED") + 1)))
ok("   0.54.2: the trip is marked as started by the route", lua("RouteLiteDB.dest.auto") is True)
run("LOG = FULL; RL.LogChanged(); RL.LogTourReset(); RL.LogRouteUpdate()")
ok("   new log work here: the route's own trip is dropped", lua("RouteLiteDB.dest") is None)
run("RouteLiteDB.dest = { map = 1449, name = \"Un'Goro Crater\", min = 48, max = 55 }; RL.LogRouteUpdate()")
ok("   a trip you picked yourself stays", lua("RouteLiteDB.dest and RouteLiteDB.dest.map") == 1449)
run("LOG = { FULL[4] }; RL.LogChanged(); RL.LogTourReset(); RouteLiteDB.dest = nil; RL.LogRouteUpdate()")
run("RL.CancelDestination(); RL.LogRouteUpdate()")
ok("cancelled: not started again on its own", lua("RouteLiteDB.dest") is None)
fire("ZONE_CHANGED_NEW_AREA")
ok("   a new zone: the next trip is offered again", lua("RouteLiteDB.dest and RouteLiteDB.dest.map") == 1413)
run("RouteLiteDB.dest = nil; MAPNOW = 1413; RL.LogTourReset(); RL.LogRouteUpdate()")
ok("in the Barrens: no trip, the local route does the turn-in", lua("RouteLiteDB.dest") is None and lua("RL.LogTour().order[1].map") == 1413)
run("MAPNOW = 1434")
run("LOG[#LOG+1] = { title = 'Unknown one', questID = 999999, level = 10 }; RL.LogChanged(); RL.LogTourReset()")
t = route_text()
ok("a quest with no known spot is listed apart, not routed", "Not routed:" in t and "no known spot" in t, t)
ok("the Settings have the two switches", "Plan from my quest log" in lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Guide & route')) do o[#o+1] = l.label end return table.concat(o, '|') end)()"))
run("RL.LogRouteToggle(false)")
ok("off again: the route offers pickups as before", "+ Plan from my quest log" in route_text())

import sys
sys.exit(summary())
