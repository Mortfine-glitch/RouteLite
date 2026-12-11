"""0.37.8: every window that scrolls shows a scroll bar on its right edge, like the quest tracker's: a thin track and a
gold thumb that shows which part of the list is on screen. It shows only when the list is longer than the window."""
from harness import *
loader(open(os.path.join(ADDON, "Data", "Spells.lua")).read(), "Data/Spells.lua", RL)
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

print("=== THE BAR ITSELF ===")
run("F = CreateFrame('Frame', nil, UIParent); B = RL.ScrollBarAdd(F, 26, 10, 16)")
ok("the window keeps its bar", lua("F.scrollBar == B"))
run("B.Update(0, 8)")
ok("a list shorter than the window: no bar", not lua("B.track:IsShown()") and not lua("B.thumb:IsShown()"))
run("B.Update(0, 10)")
ok("a list that just fits: no bar", not lua("B.thumb:IsShown()"))
run("B.Update(0, 40)")
ok("a longer list: track and thumb show", lua("B.track:IsShown()") and lua("B.thumb:IsShown()"))
ok("   the thumb starts at the top", lua("B.y") == 0)
ok("   its size matches how much is on screen (10 of 40 lines: a quarter of 160 px)", lua("B.h") == 40, lua("B.h"))
run("B.Update(15, 40)"); Y1 = lua("B.y")
ok("scrolling halfway moves the thumb halfway", Y1 == 60, Y1)
run("B.Update(30, 40)")
ok("at the end the thumb reaches the bottom", lua("B.y + B.h") == 160, lua("B.y"))
run("B.Update(0, 5000)")
ok("a huge list still gets a thumb you can see", lua("B.h") >= 12)
run("B.Update(99, 40)")
ok("an offset past the end stays inside the track", lua("B.y + B.h") <= 160)
run("B.Update(0, nil)")
ok("no list at all: nothing breaks, no bar", not lua("B.thumb:IsShown()"))

print()
print("=== EVERY WINDOW THAT SCROLLS HAS ONE ===")
run("""function Wheel(f, d) local h = f._s and f._s.OnMouseWheel; if h then h(f, d) end end
function HasBar(name) local f = _G[name]; return f ~= nil and f.scrollBar ~= nil end""")
run("UnitClass = function() return 'Hunter', 'HUNTER', 3 end; UnitLevel = function() return 1 end")
run("RL.TrainToggle()")
ok("What to train", lua("HasBar('RouteLiteTrain')"))
run("RL.PlacesToggle()")
ok("Places", lua("HasBar('RouteLitePlaces')"))
run("RL.DungeonsToggle()")
ok("Dungeons", lua("HasBar('RouteLiteDungeons')"))
run("RL.ZonesToggle()")
ok("the zone picker", lua("HasBar('RouteLiteZones')"))
run("pcall(RL.OnQuestieReady)")
ok("Quests here", lua("RL.AvailFrame() ~= nil and RL.AvailFrame().scrollBar ~= nil"))

print()
print("=== A WINDOW OF ITS OWN ===")
run("""N = 6; W = RL.WindowOpen('t378', 'Test', function() local t = {} for i = 1, N do t[i] = { text = 'Line ' .. i } end return t end)""")
ok("a detached window has a bar", lua("W.scrollBar ~= nil"))
ok("   hidden while everything fits", not lua("W.scrollBar.thumb:IsShown()"))
run("N = 80; RL.WindowRefresh('t378')")
ok("   shown once the list is longer", lua("W.scrollBar.thumb:IsShown()"))
ok("   thumb at the top", lua("W.scrollBar.y") == 0)
run("Wheel(W, -1); Wheel(W, -1); Wheel(W, -1)")
ok("   the wheel moves the thumb down", lua("W.scrollBar.y") > 0, lua("W.scrollBar.y"))
run("for i = 1, 200 do Wheel(W, -1) end"); YE = lua("W.scrollBar.y + W.scrollBar.h")
run("for i = 1, 200 do Wheel(W, 1) end")
ok("   back up: thumb at the top again", lua("W.scrollBar.y") == 0)
ok("   at the end it reached the bottom of the track", YE == lua("W.scrollBar.track._h"), YE)
run("N = 3; RL.WindowRefresh('t378')")
ok("   shrinks back: the bar goes away", not lua("W.scrollBar.thumb:IsShown()"))

print()
print("=== THE BAR STAYS CLEAR OF THE TEXT ===")
run("""function RightGap(f)
  local best = 999
  for _, c in ipairs(FRAMES) do
    if c._parent == f and c._kind == "Button" and c._pt and c._pt[1] == "TOPLEFT" and (c._w or 0) > 100 then
      local gap = (f._w or 0) - ((c._pt[2] or 0) + c._w)
      if gap < best then best = gap end
    end
  end
  return best
end""")
for name in ("RouteLiteTrain", "RouteLitePlaces", "RouteLiteDungeons", "RouteLiteZones", "RouteLiteAvailFrame"):
    g = lua("RightGap(_G['%s'])" % name)
    ok("%s: rows end at least 6 px before the right edge" % name, g is not None and 6 <= g < 999, g)
summary()
