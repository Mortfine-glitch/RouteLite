"""0.55.6: quest pins on the minimap (Jacob) and the new pin look: cursor art on a dark disc ringed in the quest's colour."""
import math
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
P = "RL.MiniPinPlace(%s)"
# map 1000 x 1000 yards, outdoor zoom 0 (466.67 yards across), minimap 140 wide (radius 70)
x, y, r = lua("{ RL.MiniPinPlace(50, 50, 50, 45, 1000, 1000, 466.67, 70, nil) }").values()
ok("a pin 50 yards north: straight up", abs(x) < 0.01 and abs(y - 50 * 140 / 466.67) < 0.01, (x, y))
x, y, r = lua("{ RL.MiniPinPlace(50, 50, 55, 50, 1000, 1000, 466.67, 70, nil) }").values()
ok("   50 yards east: to the right", abs(x - 15.0) < 0.01 and abs(y) < 0.01, (x, y))
ok("   past the edge: hidden", lua("RL.MiniPinPlace(50, 50, 80, 50, 1000, 1000, 466.67, 70, nil)") is None)
x, y, r = lua("{ RL.MiniPinPlace(50, 50, 50, 45, 1000, 1000, 466.67, 70, math.pi / 2) }").values()
ok("rotating minimap, facing west: north is to the right", abs(x - 15.0) < 0.01 and abs(y) < 0.01, (x, y))
run("""RL.AvailIndexReady = function() return false end
RL.HelperSet('rareMap', false)
LOG = { { isHeader = true, title = 'Azshara' }, { title = 'Camp Quest', questID = 9601, level = 52 } }
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function() return false end
C_QuestLog.GetQuestObjectives = function(id) return { { text = 'Spitelash slain: 2/10', finished = false } } end
RL.QuestSpotsEach = function(id, map)
  if map == 1447 and id == 9601 then return { { kind = 'slay', label = 'Spitelash', pts = { { 51, 50 }, { 52, 51 }, { 90, 90 } } } } end
  return {}
end
RL.LogChanged()
MAPNOW = 1447
RL.MapSizeYards = function() return 1000, 1000 end
Minimap = CreateFrame('Frame', 'Minimap'); Minimap:SetSize(140, 140); Minimap.GetZoom = function() return 0 end
RL.MiniPinsRefresh(true)
function MShown() local o = {} for _, p in ipairs(RL.MiniPinFrames()) do if p:IsShown() then o[#o+1] = p end end return o end""")
n = lua("#MShown()")
ok("near you: the big pin and the close dot show, the far one does not", n == 2, n)
ok("   the big pin: dark disc, quest-colour rim, cursor art", lua("(function() for _, p in ipairs(MShown()) do if p.data.one and not p.data.dot then return p.rim:IsShown() and p.icon:IsShown() and p.icon._tex end end end)()") == "Interface\\Cursor\\Attack")
run("RL.MiniPinsToggle()")
ok("Settings switch: off hides them", lua("#MShown()") == 0 and lua("RL.MiniPinsOn()") is False)
run("RL.MiniPinsToggle()")
ok("   listed in Settings", "Quest pins on the minimap" in lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('World map')) do o[#o+1] = l.label end return table.concat(o, '|') end)()"))
ok("pin art is the game's own (no new files)", all(t.startswith("Interface\\Cursor\\") or t.startswith("Interface\\GossipFrame\\") for t in lua("RL.MAP_PIN_ICON").values()))
import sys
sys.exit(summary())
