"""0.37.5: Dungeons header buttons no longer overlap; the dungeon's own window (New window) can be resized, has the
quest tooltips, and a click on a chain quest opens its steps in a window of its own."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN")
run("function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Orc','Orc',2 end; function UnitClass() return 'Warrior','WARRIOR',1 end; RL.DataSideReset(); LEVEL = 20; MAPNOW = 1413")
run("DONE = {}; C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] == true end; C_QuestLog.GetAllCompletedQuestIDs = nil")
run("RL.DungeonsToggle(); RL.DungeonsBuildJournals(); RL.DungeonsCommand('wailing')")

print("=== THE HEADER ===")
W = lua("RouteLiteDungeons:GetWidth()")
spans = [("Journal list", 78, 78 + lua("RouteLiteDungeons.modeBtn:GetWidth()"))]
run("ACT = {}; for _, f in ipairs(FRAMES) do if f._parent == RouteLiteDungeons.actions then ACT[#ACT+1] = f end end")
for b in lua("ACT").values():
    x = b._pt[2]                          # SetPoint("RIGHT", x, 0): x is 0 or negative
    right_from_edge = 26 - x            # actions frame sits 26 px from the right edge; buttons are placed by their RIGHT
    spans.append((b.GetText(b), W - right_from_edge - b.GetWidth(b), W - right_from_edge))
spans.sort(key=lambda t: t[1])
overlap = [(a[0], b[0]) for a, b in zip(spans, spans[1:]) if a[2] > b[1]]
ok("no two header buttons overlap", not overlap, overlap or [(s[0], round(s[1]), round(s[2])) for s in spans])
ok("   and none runs under the close x", max(s[2] for s in spans) <= W - 22)
# label width estimate (GameFontNormal ~6.3 px a character at 12 pt)
tight = [s[0] for s in spans if len(s[0]) * 6.3 > (s[2] - s[1]) - 8]
ok("every label fits its button", not tight, tight)

print()
print("=== THE DUNGEON'S OWN WINDOW ===")
run("RL.DungeonDetach(RL.DungeonByName and RL.DungeonByName('Wailing Caverns') or nil)")
run("""WIN = nil; for _, f in ipairs(FRAMES) do if f._name and f._name:find('^RouteLiteWindungeon') and f:IsShown() then WIN = f end end""")
if lua("WIN") is None:
    run("""for _, f in ipairs(FRAMES) do if f._parent == RouteLiteDungeons.actions and f:GetText() == 'New window' then f._s.OnClick(f) end end""")
    run("""WIN = nil; for _, f in ipairs(FRAMES) do if f._name and f._name:find('^RouteLiteWindungeon') and f:IsShown() then WIN = f end end""")
ok("New window opens the dungeon in its own window", lua("WIN ~= nil"))
ok("   it has a resize grip", lua("WIN._rlGrip ~= nil"))
ok("   as wide as the Dungeons panel", lua("WIN:GetWidth()") == W)
run("""ROW = nil; for _, f in ipairs(FRAMES) do if f._parent == WIN and f.text and f:IsShown() and (f.text._text or ''):find('Leaders of the Fang', 1, true) then ROW = f end end""")
ok("   its quest rows carry the tooltips", lua("ROW ~= nil and ROW.tip ~= nil"))
run("ROW._s.OnClick(ROW)")
run("""CHW = nil; for _, f in ipairs(FRAMES) do if f._name and f._name:find('^RouteLiteWinchain') and f:IsShown() then CHW = f end end""")
ok("clicking a chain quest there opens its steps in a window of its own", lua("CHW ~= nil"))
run("""T = {}; for _, f in ipairs(FRAMES) do if f._parent == CHW and f.text and f:IsShown() then T[#T+1] = f.text._text or '' end end; TT = table.concat(T, '\\n')""")
ok("   showing the chain's steps", "step" in clean(lua("TT")).lower() or "Steps" in clean(lua("CHW.title._text")), clean(lua("TT"))[:200])
ok("the Dungeons panel itself stayed on the dungeon", lua("RouteLiteDungeons:IsShown()") == True)
summary()
