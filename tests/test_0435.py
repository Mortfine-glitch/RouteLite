"""0.43.5: optimization pass, nothing the player sees changes. Bursts of events give one refresh, one world map
watcher that sleeps while the map is closed, the arrow only touches its texts when they change, the zones of a log
quest are worked out once, the quest-giver preview is remembered, hidden windows and bars are not redrawn."""
import os, re
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Tauren', 'Tauren', 6 end
function UnitClass() return 'Hunter', 'HUNTER', 3 end; RL.DataSideReset()
LEVEL = 30; UnitLevel = function() return LEVEL end; MAPNOW = 1434
C_Map.GetBestMapForUnit = function() return MAPNOW end
RL.OnQuestieReady()""")
SRC = {f: open(os.path.join(ADDON, f)).read() for f in ("Grind.lua", "QuestMap.lua", "MapInfo.lua", "Helpers.lua", "QuestTips.lua", "Available.lua", "Core.lua", "Arrow.lua", "Zones.lua")}

print("=== 1. ONE REFRESH PER BURST OF EVENTS ===")
run("""QUEUE = {}; REAL_AFTER = C_Timer.After; C_Timer.After = function(d, fn) QUEUE[#QUEUE + 1] = fn end""")
for e in ("QUEST_LOG_UPDATE", "PLAYER_XP_UPDATE", "QUEST_LOG_UPDATE", "PLAYER_TARGET_CHANGED", "QUEST_LOG_UPDATE"):
    fire(e)
n1 = lua("#QUEUE")
run("for _, f in ipairs(QUEUE) do f() end; QUEUE = {}")
for e in ("QUEST_LOG_UPDATE", "QUEST_LOG_UPDATE"):
    fire(e)
n2 = lua("#QUEUE")
run("for _, f in ipairs(QUEUE) do f() end; QUEUE = {}")
ok("5 events and then 2 events schedule the same number of timers (one per module, not one per event)", n1 == n2 and n1 > 0, (n1, n2))
ok("   the XP bar asks once per burst", "xpPending" in SRC["Helpers.lua"])
ok("   the nameplate stars ask once per burst", "platesPending" in SRC["QuestTips.lua"])
ok("   Quests here asks once per burst", "availPending" in SRC["Available.lua"])
run("for i = 1, 3 do fire_event = nil end; C_Timer.After = REAL_AFTER")

print()
print("=== 2. ONE WORLD MAP WATCHER ===")
ok("Grind, QuestMap and MapInfo have no OnUpdate of their own any more",
   SRC["QuestMap.lua"].count("OnUpdate") == 0 and SRC["MapInfo.lua"].count('SetScript("OnUpdate"') == 0)
ok("all three use the shared watcher", all("RL.MapWatchAdd(" in SRC[f] for f in ("Grind.lua", "QuestMap.lua", "MapInfo.lua")))
run("""CALLS = {}; RL.MapWatchAdd(function() CALLS[#CALLS + 1] = WorldMapFrame:IsShown() end, 0.25)
WorldMapFrame = CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame.GetCanvas = function() return CreateFrame('Frame') end
WorldMapFrame.GetMapID = function() return 1434 end""")
fire("ADDON_LOADED", "Blizzard_WorldMap")
run("WorldMapFrame:Show(); RL.MapWatchTick(nil, 0.1); RL.MapWatchTick(nil, 0.1)")
ok("map open: nothing before 0.25 s", lua("#CALLS") == 0)
run("RL.MapWatchTick(nil, 0.1)")
ok("   then a check", lua("#CALLS") == 1 and lua("CALLS[1]") is True)
run("WorldMapFrame:Hide(); RL.MapWatchTick(nil, 0.01)")
ok("map closed: one last call so the layers hide", lua("#CALLS") == 2 and lua("CALLS[2]") is False)
ok("   and the watcher goes to sleep", lua("RL.MapWatchAsleep()") is True)
run("RL.MapWatchTick(nil, 1)")
ok("   no more calls while closed", lua("#CALLS") == 2)
run("WorldMapFrame:Show(); for _, h in ipairs(WorldMapFrame._hooks.OnShow or {}) do h(WorldMapFrame) end")
ok("opening the map wakes it", lua("RL.MapWatchAsleep()") is False)
ok("SameKey: same values -> true, a change -> false",
   lua("(function() local t = {}; local a = RL.SameKey(t, 1, 'x', true); local b = RL.SameKey(t, 1, 'x', true); local c = RL.SameKey(t, 1, 'y', true); return (not a) and b and (not c) end)()") is True)

print()
print("=== 3. THE ARROW ONLY REDRAWS WHAT CHANGED ===")
ok("texts go through Set (compared first)", "Set(arrow.name," in SRC["Arrow.lua"] and "arrow.name:SetText(" not in SRC["Arrow.lua"])
ok("colour goes through Tint", "Tint(1, 1, 1)" in SRC["Arrow.lua"] and "arrow.tex:SetVertexColor(1, 1, 1)" not in SRC["Arrow.lua"])
run("RL.SetManualWaypoint(1434, 42, 58, '[30] Test spot', 'you picked this')")
run("""A = RouteLiteArrow; N = 0; local st = A.name.SetText; A.name.SetText = function(self, t) N = N + 1; return st(self, t) end
RL.ArrowRetarget(); N0 = N; for i = 1, 10 do A._s.OnUpdate(A, 0.06) end""")
ok("10 updates with the same target: the name is set at most once", lua("N - N0") <= 1, lua("N - N0"))
ok("   the name still reads the target", "Test spot" in clean(lua("A.name:GetText()") or ""), lua("A.name:GetText()"))
run("RL.ArrowClearManual()")

print()
print("=== 4. ZONES OF LOG QUESTS ===")
run("""LOG = {}; local n = 0
for _, it in ipairs(RL.AvailGather('now', true, 1434) or {}) do if n < 15 then n = n + 1; LOG[#LOG+1] = { title = 'Q'..n, questID = it.e.id, level = 30 } end end
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end
RL.LogChanged(); RL.LogZonesReset()""")
def snap():
    return lua("""(function() local out = {} for m, b in pairs(RL.LogZones()) do out[#out+1] = m .. '=' .. b.n .. '/' .. b.good .. '/' .. math.floor(b.xp) .. '/' .. table.concat(b.ids, ',') end table.sort(out) return table.concat(out, ';') end)()""")
a = snap()
# later: the log cache is old, the per-quest lists are kept
run("local gt = GetTime; GetTime = function() return gt() + 60 end; RL.LogChanged()")
b = snap()
run("RL.LogZonesReset(); RL.LogChanged()")
c = snap()
ok("same answer from the kept per-quest lists and worked out from scratch", a == b == c and len(a) > 0, (a[:80], b[:80]))
ok("   the log has quests in Stranglethorn", "1434=" in a, a[:120])
src = SRC["Zones.lua"]
ok("   each quest's zones are kept (questMaps)", "questMaps[qk] = maps" in src)

print()
print("=== 5. QUEST-GIVER PREVIEW REMEMBERED ===")
run("""GIVER = nil
for _, it in ipairs(RL.AvailGather('now', true, 1434)) do if it.e.givers and it.e.givers[1] then GIVER = it.e.givers[1]; break end end
G1 = RL.QuestsFromGiver(GIVER); G2 = RL.QuestsFromGiver(GIVER)""")
ok("hovering again reuses the answer", lua("G1 ~= nil and G1 == G2") is True)
run("RL.LogChanged(); G3 = RL.QuestsFromGiver(GIVER)")
ok("   a log change works it out again (same content)", lua("G3 ~= G1 and #G3.now == #G1.now") is True)
run("LEVEL = 31; G4 = RL.QuestsFromGiver(GIVER); LEVEL = 30")
ok("   a level change too", lua("G4 ~= G3") is True)

print()
print("=== 6. HIDDEN THINGS ARE NOT REDRAWN ===")
ok("the guide's tab counts tick only while the guide is shown", "RL.TabsMode() and frame:IsShown()" in SRC["Core.lua"])
ok("   and catch up when it opens", 'frame:HookScript("OnShow"' in SRC["Core.lua"])
run("""BAR = CreateFrame('StatusBar', 'MainMenuExpBar'); BAR._w = 1024; BAR:Show(); RL.XPOverlayRefresh(); O = RL.XPOverlay()
BAR:Hide(); RL.XPOverlayRefresh()""")
ok("a hidden XP bar: the overlay is hidden, nothing is worked out (as before)", lua("O:IsShown()") is False)
run("BAR:Show(); RL.XPOverlayRefresh()")
ok("   shown again: drawn again", lua("O:IsShown()") is True)

summary()
