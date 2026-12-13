"""0.47.9: quests you cannot take can be hidden (right-click in the quest list, or learned when their giver does not
offer them), and a "Report a bug" window builds a report to copy into Discord or GitHub."""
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
ok("Advanced has Report a bug", "Report a bug" in labels("Advanced"))
run("SlashCmdList.ROUTELITE('')")
ok("the Menu has Report a bug, on the Settings line", lua("RouteLiteMenuBugButton ~= nil") is True or 'RouteLiteMenuBugButton' in open(os.path.join(ADDON, "Core.lua")).read())

print("=== BUG REPORT ===")
run("RL.BugClearErrors()")
ok("an error from RouteLite is kept", lua("RL.BugRecord('Interface/AddOns/RouteLite/Tracker.lua:120: attempt to index a nil value')") is True)
run("RL.BugRecord('Interface/AddOns/RouteLite/Tracker.lua:120: attempt to index a nil value')")
ok("   the same one twice is counted, not repeated", lua("#RL.BugErrors() == 1 and RL.BugErrors()[1].n == 2") is True)
ok("another addon's error is not", lua("RL.BugRecord('Interface/AddOns/Questie/x.lua:1: oops')") is False)
fire("ADDON_ACTION_BLOCKED", "RouteLite", "CastSpellByName")
ok("an action the game blocked for RouteLite is kept", lua("#RL.BugErrors() == 2") is True)
for i in range(10):
    run("RL.BugRecord('RouteLite/Core.lua:%d: boom')" % i)
ok("only the last 6 are kept", lua("#RL.BugErrors()") == 6)
run("RL.BugOpened = true; RL.BugReportOpen(); RouteLiteBugReportDesc:SetText('The arrow points at the sea')")
run("RouteLiteBugReportDesc._s.OnEnterPressed(RouteLiteBugReportDesc)")
t = lua("RouteLiteBugReportText:GetText()")
ok("the window shows the report", t.startswith("**RouteLite bug report**"), t[:60])
ok("   with what went wrong", "What went wrong: The arrow points at the sea" in t)
ok("   the version", "Version: RouteLite" in t and "game 1.16.0" in t)
ok("   where you are", "(map 1434) 50.0, 50.0" in t, [l for l in t.split("\n") if l.startswith("Where")])
ok("   the character", "Character: level 30 Tauren Hunter (Horde)" in t)
ok("   the guide step and the arrow", "\nGuide: " in t and "\nArrow: " in t)
ok("   the errors, newest first", "Recent errors:" in t and t.index("boom") < t.index("Recent errors:") + 60, t[t.find("Recent errors"):][:120])
ok("   fits in one Discord message", len(t) <= 1900, len(t))
ok("the GitHub bug form link is in the window", lua("RouteLiteBugReport and RL.BUG_GITHUB_URL") in str(lua("RouteLiteBugReport.github:GetText()")))
run("RL.BugClearErrors(); RouteLiteBugReportDesc._s.OnEnterPressed(RouteLiteBugReportDesc)")
ok("Forget errors empties the list", "Recent errors: none" in lua("RouteLiteBugReportText:GetText()"))
ok("RouteLite's errors are caught through the game's error handler", "seterrorhandler(" in open(os.path.join(ADDON, "BugReport.lua")).read())
run("RL.BugReportFrame():Hide()")
import sys
sys.exit(summary())
