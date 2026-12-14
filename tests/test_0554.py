"""0.55.4: quest pins like pfQuest (Jacob): a big pin in the middle of each thing's biggest camp, a dot in the quest's
colour at every other spawn, near-copies skipped; hover fades the other quests; no redraw when the log did not really
change (pins blinked); zoom only resizes; Pin size; /rlite pins."""
import os
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""RL.AvailIndexReady = function() return false end
RL.HelperSet('rareMap', false)
LOG = { { isHeader = true, title = 'Azshara' }, { title = 'Camp Quest', questID = 9601, level = 52 }, { title = 'Other Quest', questID = 9602, level = 53 } }
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function() return false end
OBJ = { [9601] = { { text = 'Spitelash slain: 2/10', finished = false } }, [9602] = { { text = 'Shard: 0/5', finished = false } } }
C_QuestLog.GetQuestObjectives = function(id) return OBJ[id] or {} end
CAMP = {}
for i = 0, 5 do CAMP[#CAMP + 1] = { 40 + i * 1.5, 30 + i * 1.2 } end   -- a camp of 6
CAMP[#CAMP + 1] = { 40.3, 30.2 }                                     -- a near-copy of the first
CAMP[#CAMP + 1] = { 70, 70 }                                         -- a lone spawn far away
RL.QuestSpotsEach = function(id, map)
  if map ~= 1447 then return {} end
  if id == 9601 then return { { kind = 'slay', label = 'Spitelash', pts = CAMP } } end
  if id == 9602 then return { { kind = 'loot', label = 'Shard', pts = { { 20, 20 }, { 25, 25 } } } } end
  return {}
end
RL.LogChanged()
function Pins() local o = {} for _, d in ipairs(RL.QuestMapPins(1447)) do if d.kind == 'obj' then o[#o+1] = d end end return o end""")
n_big = lua("(function() local n = 0 for _, d in ipairs(Pins()) do if d.id == 9601 and not d.dot then n = n + 1 end end return n end)()")
n_dot = lua("(function() local n = 0 for _, d in ipairs(Pins()) do if d.id == 9601 and d.dot then n = n + 1 end end return n end)()")
ok("one big pin per thing", n_big == 1, n_big)
ok("   a dot at every other spawn, the near-copy skipped (8 spawns: 1 big + 6 dots)", n_dot == 6, n_dot)
ok("   the big pin sits in the camp, not on the lone spawn", lua("(function() for _, d in ipairs(Pins()) do if d.id == 9601 and not d.dot then return d.x < 50 end end end)()") is True)
ok("   the lone far spawn still has its dot", lua("(function() for _, d in ipairs(Pins()) do if d.dot and d.x == 70 then return true end end return false end)()") is True)
c1 = lua("(function() for _, d in ipairs(Pins()) do if d.id == 9601 then return table.concat(d.color, ',') end end end)()")
c2 = lua("(function() for _, d in ipairs(Pins()) do if d.id == 9602 then return table.concat(d.color, ',') end end end)()")
ok("each quest has its own colour", c1 and c2 and c1 != c2, (c1, c2))
run("""WorldMapFrame = WorldMapFrame or CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame:Show()
WorldMapFrame.GetMapID = function() return 1447 end
CAN = CreateFrame('Frame'); CAN:SetSize(1000, 667); CSC = 1; CAN.GetEffectiveScale = function() return CSC end
UIParent.GetEffectiveScale = function() return 1 end
WorldMapFrame.GetCanvas = function() return CAN end
RL.QuestMapRefresh(true)
function Shown() local o = {} for _, p in ipairs(RL.QuestMapPinFrames()) do if p:IsShown() and p.data then o[#o+1] = p end end return o end
DOT, BIG, OTHER = nil, nil, nil
for _, p in ipairs(Shown()) do
  if p.data.dot and p.data.id == 9601 then DOT = p elseif p.data.one and p.data.id == 9601 then BIG = p elseif p.data.id == 9602 then OTHER = p end
end""")
ok("drawn: dots as coloured discs, big pins as round icons in the ring", lua("DOT.dot:IsShown() and not DOT.ring:IsShown() and BIG.ring:IsShown() and BIG.icon:IsShown()") is True)
ok("   dots under the big pins", lua("DOT:GetFrameLevel() < BIG:GetFrameLevel()") is True)
run("DOT._s.OnEnter(DOT)")
ok("hover: the other quest's pins fade, its own stay", abs(lua("OTHER:GetAlpha()") - 0.3) < 0.01 and abs(lua("BIG:GetAlpha()") - 1) < 0.01)
run("DOT._s.OnLeave(DOT)")
ok("   leave: all back", abs(lua("OTHER:GetAlpha()") - 1) < 0.01)
run("""DRAWN = 0
local orig = BIG.ClearAllPoints; for _, p in ipairs(RL.QuestMapPinFrames()) do local o = p.ClearAllPoints; p.ClearAllPoints = function(self) DRAWN = DRAWN + 1; return o(self) end end
RL.LogChanged(); RL.QuestMapRefresh()""")
ok("a log update with nothing new: the pins are not drawn again (they blinked)", lua("DRAWN") == 0, lua("DRAWN"))
w1 = lua("BIG:GetWidth()")
run("CSC = 2; RL.QuestMapRefresh()")
ok("zoom: the pins are resized, not drawn again", lua("DRAWN") == 0 and abs(lua("BIG:GetWidth()") - w1 / 2) < 0.01, (lua("DRAWN"), w1, lua("BIG:GetWidth()")))
run("OBJ[9601][1].text = 'Spitelash slain: 3/10'; RL.LogChanged(); RL.QuestMapRefresh()")
ok("   real progress: drawn again", lua("DRAWN") > 0)
w2 = lua("BIG:GetWidth()")
run("RL.MapPinScaleCycle()")
ok("Pin size: normal -> large", lua("RL.MapPinScaleName()") == "large" and lua("BIG:GetWidth()") > w2)
run("RL.MapPinScaleCycle()")
ok("   then small", lua("RL.MapPinScaleName()") == "small")
run("RL.MapPinScaleCycle()")
ok("   listed in Settings", "Pin size" in lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('World map')) do o[#o+1] = l.label end return table.concat(o, '|') end)()"))
run("SAID = {}; RL.Print = function(m) SAID[#SAID + 1] = m end; SlashCmdList.ROUTELITE('pins')")
said = lua("table.concat(SAID, '|')") or ""
ok("/rlite pins: what the open map shows", "1 big" not in said and "spawn dots" in said and "big" in said, said)
ok("   and a line when they are drawn again", lua("(function() SAID = {}; OBJ[9601][1].text = 'Spitelash slain: 4/10'; RL.LogChanged(); RL.QuestMapRefresh(); return table.concat(SAID, '|') end)()").startswith("Map pins:"))
import sys
sys.exit(summary())
