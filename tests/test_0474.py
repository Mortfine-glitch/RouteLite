from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("MAPNOW = 1429; C_Map.CanSetUserWaypointOnMap = function() return true end; RL.TrackerShow()")
run("""
INLOG = { [500] = true }; OBJ = { { finished = false }, { finished = false } }; DONE = false
C_QuestLog.GetLogIndexForQuestID = function(id) return INLOG[id] and 1 or nil end
C_QuestLog.GetQuestObjectives = function() return OBJ end
C_QuestLog.IsComplete = function() return DONE end
""")

print("=== 0.47.4: A WAYPOINT ON AN OBJECTIVE GOES WHEN IT IS DONE ===")
run("""
ROW = nil
for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f._s and f._s.OnClick and f.text then ROW = f end end
ROW.onClick = nil; ROW.target = { map = 1429, x = 40, y = 60 }; ROW.watch = { qid = 500, obj = 2 }
ROW.text:SetText('   Wolves slain: 3/8')
ROW._s.OnClick(ROW)
""")
ok("the click keeps which objective it is", lua("RL.ArrowManual() and RL.ArrowManual().watch and RL.ArrowManual().watch.obj") == 2)
ok("   and the map pin is set", lua("USERWP ~= nil") == True)
run("OBJ[1].finished = true"); fire("QUEST_LOG_UPDATE")
ok("another objective done: the waypoint stays", lua("RL.ArrowManual() ~= nil") == True)
run("OBJ[2].finished = true"); fire("QUEST_LOG_UPDATE")
ok("that objective done: the arrow lets go", lua("RL.ArrowManual()") is None)
ok("   and the map pin is removed", lua("USERWP") is None)
ok("   with a line in chat", "Waypoint removed" in (lua("PRINTED[#PRINTED]") or ""), lua("PRINTED[#PRINTED]"))

print()
print("=== QUEST TITLE: GOES WHEN ALL IS DONE; TURN IN: WHEN THE QUEST LEAVES THE LOG ===")
run("OBJ = { { finished = false } }; RL.SetManualWaypoint(1429, 41, 61, 'Quest', nil, { qid = 500, head = true })")
fire("QUEST_LOG_UPDATE")
ok("not done yet: stays", lua("RL.ArrowManual() ~= nil") == True)
run("DONE = true"); fire("QUEST_LOG_UPDATE")
ok("quest complete: the title's waypoint goes", lua("RL.ArrowManual()") is None)
run("RL.SetManualWaypoint(1429, 42, 62, 'Turn in', nil, { qid = 500 })"); fire("QUEST_LOG_UPDATE")
ok("turn in waypoint stays while the quest is in the log", lua("RL.ArrowManual() ~= nil") == True)
run("INLOG[500] = nil"); fire("QUEST_TURNED_IN", 500)
ok("turned in: it goes", lua("RL.ArrowManual()") is None)

print()
print("=== YOUR OWN PINS ARE LEFT ALONE ===")
run("INLOG[500] = true; OBJ = { { finished = false } }; RL.SetManualWaypoint(1429, 43, 63, 'Obj', nil, { qid = 500, obj = 1 })")
run("USERWP = UiMapPoint.CreateFromCoordinates(1429, 0.10, 0.20)")
run("OBJ[1].finished = true"); fire("QUEST_LOG_UPDATE")
ok("a pin you moved yourself is not cleared", lua("USERWP ~= nil") == True)
run("RL.SetManualWaypoint(1429, 44, 64, 'Spot', nil, nil)"); fire("QUEST_LOG_UPDATE")
ok("a waypoint not tied to a quest line stays", lua("RL.ArrowManual() ~= nil") == True)
import sys
sys.exit(summary())
