"""0.40.2: quests locked behind a profession are hidden when you don't have it (or not enough skill), and come back
as soon as you learn it."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
src = open(os.path.join(ADDON, "Data", "Skills.lua")).read()
run("local f = loadstring(%r); f('RouteLite', RL)" % src)
ok("the skill data is loaded", lua("RL.DATA.QSKILL[2751][1]") == 164 and lua("RL.DATA.QSKILL[2751][2]") == 140)
ok("   about 230 quests need a profession", 200 < lua("(function() local n = 0 for _ in pairs(RL.DATA.QSKILL) do n = n + 1 end return n end)()") < 400)
ok("the quest's skill comes from the data", lua("RL.QuestSkill(1578)[1]") == 164)
ok("   or from Questie when it has it", lua("RL.QuestSkill(1, {186, 50})[1]") == 186)
ok("   none for a normal quest", lua("RL.QuestSkill(7)") is None)
ok("no skill list readable: nothing is hidden", lua("RL.HasQuestSkill({164, 1})") is True)
run("""
SK = { {"Professions", true}, {"Mining", false, 142, 150}, {"Secondary Skills", true}, {"Cooking", false, 60, 75} }
function GetNumSkillLines() return #SK end
function GetSkillLineInfo(i) local s = SK[i]; return s[1], s[2], true, s[3], 0, 0, s[4] end
RL.SkillRanksChanged()
""")
ok("Blacksmithing quest, no Blacksmithing: hidden", lua("RL.HasQuestSkill({164, 25})") is False)
ok("Mining 142, quest needs 50: shown", lua("RL.HasQuestSkill({186, 50})") is True)
ok("Cooking 60, quest needs 225: hidden", lua("RL.HasQuestSkill({185, 225})") is False)
ok("a skill RouteLite does not know is left alone", lua("RL.HasQuestSkill({762, 1})") is True)
E = "{ id = 1578, lvl = 1, maxLvl = 0, pre1 = {}, preG = {}, excl = {}, skill = RL.QuestSkill(1578) }"
ok("the quest list status says 'skill'", lua("RL.StatusChecker()(%s)" % E) == "skill")
run("table.insert(SK, 2, {'Blacksmithing', false, 30, 75}); RL.SkillRanksChanged()")
ok("learn Blacksmithing: the quest is back", lua("RL.StatusChecker()(%s)" % E) == "ok")
run("function GetLocale() return 'deDE' end")
ok("another game language: nothing is hidden", lua("RL.HasQuestSkill({171, 1})") is True)
run("function GetLocale() return 'enUS' end")
src = open(os.path.join(ADDON, "Available.lua")).read()
ok("both quest lists keep the skill", src.count("skill = RL.QuestSkill(id, c(q.requiredSkill))") == 2)
summary()
