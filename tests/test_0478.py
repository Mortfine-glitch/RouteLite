"""0.47.8: a quest line's map pin stays after you reach the spot and goes when the objective is done; a plain pin
goes when you arrive; a quest giver's pin goes once you have the quest."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""MAPNOW = 1429; C_Map.CanSetUserWaypointOnMap = function() return true end
INLOG = { [500] = true }; OBJ = { { finished = false } }; FLAGGED = {}
C_QuestLog.GetLogIndexForQuestID = function(id) return INLOG[id] and 1 or nil end
C_QuestLog.GetQuestObjectives = function() return OBJ end
C_QuestLog.IsComplete = function() return false end
C_QuestLog.IsQuestFlaggedCompleted = function(id) return FLAGGED[id] == true end
CreateVector2D = function(x, y) return { x = x, y = y } end
C_Map.GetWorldPosFromMapPos = function(m, v) return 0, { GetXY = function() return v.x * 1000, v.y * 1000 end } end
LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }
RL.questieReady = true; RL.OnQuestieReady(); RL.TrackerShow()""")

print("=== YOU REACH THE SPOT BEFORE THE OBJECTIVE IS DONE ===")
run("RL.SetManualWaypoint(1429, 50, 50, 'Wolves slain: 0/8', nil, { qid = 500, obj = 1 }); RL.ArrowRetarget()")
ok("arrived: the arrow goes back to the route", lua("RL.ArrowManual()") is None, lua("tostring(RL.ArrowManual())"))
ok("   but the pin stays while you kill wolves", lua("USERWP ~= nil") == True)
run("OBJ[1].finished = true"); fire("QUEST_LOG_UPDATE")
ok("objective done: the pin goes", lua("USERWP") is None)

print("=== A PLAIN PIN ===")
run("RL.SetManualWaypoint(1429, 50, 50, 'Flight master', nil); RL.ArrowRetarget()")
ok("goes when you arrive", lua("USERWP") is None and lua("RL.ArrowManual()") is None)

print("=== A QUEST GIVER ===")
run("RL.SetManualWaypoint(1429, 30, 30, 'Bob', nil, { qid = 600, pickup = true })"); fire("QUEST_LOG_UPDATE")
ok("stays until you take the quest", lua("USERWP ~= nil and RL.ArrowManual() ~= nil") == True)
run("INLOG[600] = true"); fire("QUEST_ACCEPTED", 600); fire("QUEST_LOG_UPDATE")
ok("quest taken: arrow and pin go", lua("USERWP") is None and lua("RL.ArrowManual()") is None)
import sys
sys.exit(summary())
