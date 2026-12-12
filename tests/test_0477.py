"""0.47.7: the turn-in '?' shows on the map for quests the game does not call complete (talk-only quests, all
objectives done) and for quests handed in at an object."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""MAPNOW = 1413; RL.AREA_TO_MAP = RL.AREA_TO_MAP or {}; RL.AREA_TO_MAP[17] = 1413
LOG = { { isHeader = true, title = 'The Barrens' }, { questID = 500, title = 'Talk to Bob', level = 20 },
        { questID = 501, title = 'Kill things', level = 20 }, { questID = 502, title = 'Read the board', level = 20 } }
OBJ = { [500] = {}, [501] = { { finished = true, text = 'x' } }, [502] = { { finished = false, text = 'y' } } }
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.GetQuestObjectives = function(id) return OBJ[id] end
C_QuestLog.IsComplete = function() return false end
LibQuestieDB = {
  Quest = { GetAllIds = function() return {} end, Exists = function() return true end, name = function() return 'Q' end,
            objectives = function() return nil end,
            finishedBy = function(id) if id == 502 then return { nil, { 9001 } } end return { { 7777 } } end },
  Npc = { GetAllIds = function() return {} end, name = function() return 'Bob' end,
          spawns = function() return { [17] = { { 50, 50 } } } end },
  Object = { name = function() return 'Wanted Board' end, spawns = function() return { [17] = { { 60, 40 } } } end },
}
RL.questieReady = true; RL.OnQuestieReady()""")
qs = {}
run("TQ = {}; for _, q in ipairs(RL.TrackerQuests()) do TQ[q.id] = q.complete end")
ok("a talk-only quest (no objectives) counts as ready", lua("TQ[500]") is True)
ok("a quest with all objectives done counts as ready", lua("TQ[501]") is True)
ok("one with work left does not", lua("TQ[502]") is False)
run("TI = RL.QuestTurnIn(502, 1413)")
ok("a quest handed in at an object has a turn-in spot", lua("TI ~= nil and TI.pts[1][1] == 60 and TI.npc == 'Wanted Board'") is True)
run("OBJ[502][1].finished = true; P = {}; for _, p in ipairs(RL.QuestMapPins(1413)) do if p.kind == 'turnin' then P[p.id] = true end end")
ok("all three show a '?' on the map", lua("P[500] and P[501] and P[502]") is True)
import sys
sys.exit(summary())
