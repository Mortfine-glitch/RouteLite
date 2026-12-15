"""0.55.2: a map pin for each thing to kill, click or loot (Jacob: like Questie). Each tablet of Stealing Knowledge has its
own pin with its own objective in the tooltip; a done one has no pin; our own icons by kind; Settings > World map."""
import os
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""RL.AvailIndexReady = function() return false end
RL.HelperSet('rareMap', false)
LOG = { { isHeader = true, title = 'Azshara' }, { title = 'Stealing Knowledge', questID = 3517, level = 52 } }
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function() return false end
OBJ = { { text = "Tablet of Beth'Amara: 0/1", finished = false }, { text = "Tablet of Jin'yael: 0/1", finished = false },
        { text = "Tablet of Markri: 1/1", finished = true }, { text = "Tablet of Sael'hai: 0/1", finished = false } }
C_QuestLog.GetQuestObjectives = function(id) if id == 3517 then return OBJ end return {} end
RL.QuestSpotsEach = function(id, map)
  if id ~= 3517 or map ~= 1447 then return {} end
  return { { kind = 'object', label = "Tablet of Beth'Amara", pts = { { 40, 30 } } },
           { kind = 'object', label = "Tablet of Jin'yael", pts = { { 41, 31 } } },
           { kind = 'object', label = 'Tablet of Markri', pts = { { 60, 70 } } },
           { kind = 'object', label = "Tablet of Sael'hai", pts = { { 20, 50 } } } }
end
RL.LogChanged()""")
qs = lua("(function() local o = {} for _, q in ipairs(RL.TrackerQuests()) do o[#o+1] = q.id .. ':' .. #(q.objectives or {}) end return table.concat(o, ',') end)()")
ok("the test quest is in the log with its 4 objectives", qs == "3517:4", qs)
P = "(function() local o = {} for _, d in ipairs(RL.QuestMapPins(1447)) do if d.kind == 'obj' then o[#o+1] = d.what .. '@' .. math.floor(d.x) end end return table.concat(o, '|') end)()"
pins = lua(P)
ok("one pin per tablet, at its own spot", pins.count("|") == 2 and "Beth'Amara@40" in pins and "Sael'hai@20" in pins, pins)
ok("   the tablet already looted has no pin", "Markri" not in pins, pins)
run("""LIST = {} for _, d in ipairs(RL.QuestMapPins(1447)) do if d.kind == 'obj' then LIST[#LIST+1] = d end end
function TipOf(list) local o = {} for _, l in ipairs(RL.QuestMapTipLines(list)) do o[#o+1] = l.text end return table.concat(o, '|') end""")
t = lua("TipOf({ LIST[1] })")
ok("a pin's tooltip: the quest, then only its own objective", t.startswith("[52] Stealing Knowledge|  Tablet of Beth'Amara: 0/1") and "Jin'yael" not in t and "Sael'hai" not in t, t)
t = lua("TipOf({ LIST[1], LIST[2] })")
ok("   two pins on top of each other: the quest once, both tablets", t.count("Stealing Knowledge") == 1 and "Beth'Amara: 0/1" in t and "Jin'yael: 0/1" in t, t)
ok("0.55.3: the game's own icons (no new files to load)", "Interface\\" in lua("RL.MAP_PIN_ICON.object") and "AddOns" not in lua("RL.MAP_PIN_ICON.slay"))
ok("   a tablet pin uses the cog (0.55.6: the use cursor)", lua("LIST[1].obj") == "object" and "Interact" in lua("RL.MAP_PIN_ICON.object"))
run("""WorldMapFrame = WorldMapFrame or CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame:Show()
WorldMapFrame.GetMapID = function() return 1447 end
CAN = CAN or CreateFrame('Frame'); CAN:SetSize(1000, 667); WorldMapFrame.GetCanvas = function() return CAN end
RL.QuestMapRefresh(true)
PIN = nil; for _, p in ipairs(RL.QuestMapPinFrames()) do if p:IsShown() and p.data and p.data.one then PIN = p end end""")
ok("   0.55.6: drawn on a dark disc ringed in the quest's colour", lua("PIN ~= nil and PIN.icon:IsShown() and PIN.rim:IsShown() and not PIN.ring:IsShown()") is True and "Cursor" in lua("PIN.icon._tex"))
ok("the objective is found by name", lua("RL.QuestMapObjectiveFor({ { text = 'Bloodsail Swashbuckler slain: 3/10' } }, 'Bloodsail Swashbucklers') ~= nil") is True)
run("RL.MapPinsEachToggle()")
ok("Settings > World map: off goes back to one pin per area for the quest", lua("RL.MapPinsEach()") is False and "Tablet" not in lua(P).replace("Tablet", "") and lua("(function() for _, d in ipairs(RL.QuestMapPins(1447)) do if d.one then return true end end return false end)()") is False)
run("RL.MapPinsEachToggle()")
ok("   listed in Settings", "A pin for each objective" in lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('World map')) do o[#o+1] = l.label end return table.concat(o, '|') end)()"))
src = open(os.path.join(ADDON, "Stops.lua")).read()
ok("an item from objects (tablets, chests) is a thing to click, from mobs a thing to loot", 'kind = "object", label = label, pts = fromObj' in src and 'kind = "loot", label = label, pts = fromNpc' in src)
import sys
sys.exit(summary())
