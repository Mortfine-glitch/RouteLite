"""0.47.3: scroll bars you can drag (hold the thumb, or click the track to jump), on every list, the quest tracker
and the settings included; the classic dungeons use the game's own maps instead of bundled pictures."""
from harness import *
loader(open(os.path.join(ADDON, "Data", "Spells.lua")).read(), "Data/Spells.lua", RL)
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

print("=== DRAGGING A BAR ===")
# a window with 10 rows of 16 px from 26 px down; the wheel works like every RouteLite window's
run("""F = CreateFrame('Frame', nil, UIParent); OFF = 0; TOTAL = 40
F:SetScript('OnMouseWheel', function(_, d) OFF = math.max(0, OFF - d); local m = math.max(0, TOTAL - 10); if OFF > m then OFF = m end; F.scrollBar.Update(OFF, TOTAL) end)
B = RL.ScrollBarAdd(F, 26, 10, 16); B.Update(0, TOTAL)
B.hit._top = 500
function At(y) CURSOR_Y = 500 - y end          -- the cursor y pixels below the track's top
function Down(y) At(y); B.hit._s.OnMouseDown(B.hit, 'LeftButton') end
function Move(y) At(y); if B.hit._s.OnUpdate then B.hit._s.OnUpdate(B.hit, 0.02) end end
function Up() B.hit._s.OnMouseUp(B.hit, 'LeftButton') end""")
ok("a hit strip about 10 px wide covers the track", lua("B.hit._w") == 10 and lua("B.hit._h") == 160, lua("B.hit._w"))
ok("   it sits above the rows", lua("B.hit:GetFrameLevel() > F:GetFrameLevel()"))
ok("   shown with the bar", lua("B.hit:IsShown()") == True)
run("Down(20)")   # thumb is 0..40
ok("holding the thumb does not jump", lua("OFF") == 0, lua("OFF"))
run("Move(80)")   # thumb top moves 60 px of 120 room -> half of 30
ok("dragging it down scrolls the list with it", lua("OFF") == 15, lua("OFF"))
ok("   the thumb follows the cursor", lua("B.y") == 60, lua("B.y"))
ok("   it brightens while held", lua("B.thumb._col[4]") == 1)
run("Move(500)")
ok("dragging past the end stops at the last line", lua("OFF") == 30, lua("OFF"))
run("Move(-300)")
ok("dragging past the top stops at the first line", lua("OFF") == 0, lua("OFF"))
run("Up(); Move(100)")
ok("letting go ends the drag", lua("OFF") == 0 and lua("B.hit._s.OnUpdate") is None)
ok("   the thumb goes back to its usual gold", lua("B.thumb._col[4]") == 0.9)
run("Down(140); Up()")
ok("clicking the track jumps there (thumb centred on the cursor)", lua("OFF") == 30, lua("OFF"))
run("Down(80); Up()")
ok("   clicking mid track jumps to the middle", lua("OFF") == 15, lua("OFF"))
run("B.hit._s.OnEnter(B.hit)")
ok("the thumb brightens under the mouse", lua("B.thumb._col[4]") == 1)
run("B.hit._s.OnLeave(B.hit)")
ok("   and dims again when the mouse leaves", lua("B.thumb._col[4]") == 0.9)
run("B.hit._s.OnMouseWheel(B.hit, 1)")
ok("the wheel still works over the bar", lua("OFF") == 14, lua("OFF"))
run("B.hit._s.OnMouseDown(B.hit, 'RightButton')")
ok("a right click does nothing", lua("OFF") == 14 and lua("B.hit._s.OnUpdate") is None)
run("B.hit._scale = 2; B.hit._top = 250; CURSOR_Y = (250 - 140) * 2; B.hit._s.OnMouseDown(B.hit, 'LeftButton'); Up()")
ok("UI scale is taken into account", lua("OFF") == 30, lua("OFF"))
run("TOTAL = 8; OFF = 0; B.Update(0, TOTAL)")
ok("a list that fits: no bar and no hit strip", not lua("B.hit:IsShown()"))
run("B.hit._scale = 1; B.hit._top = 500; Down(80)")
ok("   clicking where it was does nothing", lua("OFF") == 0 and lua("B.hit._s.OnUpdate") is None)
run("TOTAL = 40; B.Update(0, TOTAL); Down(20); B.hit:Hide()")
ok("hiding the window mid drag ends the drag", lua("B.hit._s.OnUpdate") is None and not lua("B.dragging"))

print()
print("=== EVERY LIST DRAGS ===")
run("""function Drag(f, frac)
  local b = f.scrollBar; b.hit._top = 500; b.hit._scale = 1
  CURSOR_Y = 500 - (b.h / 2); b.hit._s.OnMouseDown(b.hit, 'LeftButton')
  CURSOR_Y = 500 - (b.h / 2) - (b.trackH - b.h) * frac; b.hit._s.OnUpdate(b.hit, 0.02)
  b.hit._s.OnMouseUp(b.hit, 'LeftButton')
  return b.offset, math.max(1, b.total - b.rows)
end""")
run("UnitClass = function() return 'Hunter', 'HUNTER', 3 end; UnitLevel = function() return 1 end")
run("RL.TrainToggle(); RL.PlacesToggle(); RL.DungeonsToggle(); RL.ZonesToggle()")
for name in ("RouteLiteTrain", "RouteLitePlaces", "RouteLiteDungeons", "RouteLiteZones"):
    sb = lua("_G['%s'].scrollBar and _G['%s'].scrollBar.shown" % (name, name))
    if not sb:
        ok("%s: list short here, bar hidden (nothing to drag)" % name, sb in (False, None))
        continue
    run("O, M = Drag(_G['%s'], 1)" % name)
    ok("%s: dragging to the bottom reaches the last line" % name, lua("O == M"), lua("O") )
    run("O, M = Drag(_G['%s'], -1)" % name)
    ok("%s: and back to the top" % name, lua("O") == 0)
run("""N = 80; W = RL.WindowOpen('t473', 'Test', function() local t = {} for i = 1, N do t[i] = { text = 'Line ' .. i } end return t end)""")
run("O, M = Drag(W, 0.5)")
ok("a detached window drags to the middle", abs(lua("O") - lua("M") / 2) <= 1, (lua("O"), lua("M")))
ok("   and its list moved with it", lua("W.offset") == lua("O"))

print()
print("=== THE QUEST TRACKER AND SETTINGS ===")
ok("the tracker uses the shared bar", lua("RouteLiteTracker.scrollBar ~= nil and RouteLiteTracker.scrollBar.thumb == RouteLiteTracker.thumb"))
ok("   its hit strip covers its 14 rows", lua("RouteLiteTracker.scrollBar.hit._h") == 14 * 15)
run("S = RL.SettingsOpen('Look')")
ok("the settings window has a bar too", lua("S.scrollBar ~= nil"))
run("S.topic = 'Helpers'; S.offset = 0; RL.SettingsRefresh()")
if lua("S.scrollBar.shown"):
    run("O, M = Drag(S, 1)")
    ok("   dragging it reaches the last setting (its wheel moves 2 lines a notch)", lua("O == M and S.offset == M"), (lua("O"), lua("M"), lua("S.offset")))
    run("O, M = Drag(S, -1)")
    ok("   and back to the first", lua("S.offset") == 0)
else:
    ok("   Helpers fits: no bar (unexpected)", False)

print()
print("=== GAME MAPS FOR THE CLASSIC DUNGEONS ===")
dm = open(os.path.join(ADDON, "Data", "DungeonMaps.lua")).read()
for pref in ("ZulFarrak\\\\ZulFarrak", "TheTempleOfAtalHakkar1_", "BlackrockSpire1_", "BlackrockSpire6_", "BlackrockSpire7_", "ShadowfangKeep4_"):
    ok("uses the game's %s tiles" % pref.split("\\\\")[-1], pref in dm)
media = os.listdir(os.path.join(ADDON, "Media", "DJ"))
for gone in ("ZulFarrakMap", "SunkenTempleMap", "UpperBlackrockSpireMap", "LowerBlackrockSpire1", "ShadowfangKeep313Fresh"):
    ok("no bundled picture for %s any more" % gone, not any(m.startswith(gone) for m in media))
summary()
